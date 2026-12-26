#!/usr/bin/env bash
# launch.sh - Game execution, runtime environment preparation, and DLL overrides

GAMERUN_FALLBACK_WIDTH="${GAMERUN_FALLBACK_WIDTH:-1920}"
GAMERUN_FALLBACK_HEIGHT="${GAMERUN_FALLBACK_HEIGHT:-1080}"
GAMERUN_DEFAULT_FILTER="${GAMERUN_DEFAULT_FILTER:-fsr}"
GAMERUN_DEFAULT_SHARPNESS="${GAMERUN_DEFAULT_SHARPNESS:-2}"

is_valid_filter() {
  case "${1:-}" in
    linear|nearest|fsr|nis|pixel|sgsr) return 0 ;;
    *) return 1 ;;
  esac
}

is_valid_sharpness() {
  [[ "${1:-}" =~ ^[0-9]+$ ]] && [ "$1" -ge 0 ] && [ "$1" -le 20 ]
}

# Resolves resolution from declarative profiles.json presets, "native",
# explicit WxH (e.g. 1280x720), or arbitrary height (16:9 even width).
resolve_resolution() {
  local spec="${1:-}" out_w="$2" out_h="$3" preset="" key h w
  spec="${spec,,}"
  [ "$spec" = "native" ] && { echo "$out_w" "$out_h"; return 0; }

  # Try exact key and height-without-trailing-"p" against profiles.json
  if declare -F get_resolution_preset >/dev/null 2>&1; then
    preset="$(get_resolution_preset "$spec")"
    if [ -z "$preset" ] && [[ "$spec" =~ ^([0-9]+)p$ ]]; then
      key="${BASH_REMATCH[1]}"
      preset="$(get_resolution_preset "$key")"
    fi
    [ -n "$preset" ] && spec="${preset,,}"
  fi

  if [[ "$spec" =~ ^([0-9]+)x([0-9]+)$ ]]; then
    w="${BASH_REMATCH[1]}"
    h="${BASH_REMATCH[2]}"
    if [ "$w" -gt 0 ] && [ "$h" -gt 0 ]; then
      echo "$w" "$h"
      return 0
    fi
  elif [[ "$spec" =~ ^([0-9]+)p?$ ]]; then
    h="${BASH_REMATCH[1]}"
    if [ "$h" -ge 240 ] && [ "$h" -le 4320 ]; then
      w=$(( ((h * 16 / 9) + 1) / 2 * 2 ))
      echo "$w" "$h"
      return 0
    fi
  fi
  return 1
}

can_inherit_caps() {
  local key val no_new_privs=1 cap_bnd=0
  [ -r /proc/self/status ] || return 1
  while read -r key val _; do
    case "$key" in
      NoNewPrivs:) no_new_privs="$val" ;;
      CapBnd:) cap_bnd="$val" ;;
    esac
  done < /proc/self/status
  # NixOS security wrapper calls capset() for CAP_SETPCAP (8) and CAP_SYS_NICE (23)
  # and aborts with EPERM under NoNewPrivs=1 or a dropped bounding set (e.g. bwrap).
  [ "$no_new_privs" = "0" ] && [[ "$cap_bnd" =~ ^[0-9a-fA-F]+$ ]] && (( (16#$cap_bnd & 0x800100) == 0x800100 ))
}

find_gamescope() {
  if [ -x "/run/wrappers/bin/gamescope" ] && can_inherit_caps; then
    echo "/run/wrappers/bin/gamescope"
  else
    command -v gamescope 2>/dev/null || echo "gamescope"
  fi
}

get_display_geometry() {
  local drm_dir="${GAMERUN_DRM_DIR:-/sys/class/drm}"
  local mode="" conn
  for conn in "$drm_dir"/*; do
    if [ -f "$conn/status" ] && [ "$(<"$conn/status")" = "connected" ] && [ -s "$conn/modes" ]; then
      mode="$(head -n 1 "$conn/modes")"
      if [[ "$mode" =~ ^([0-9]+)x([0-9]+) ]]; then
        echo "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
        return 0
      fi
    fi
  done

  echo "$GAMERUN_FALLBACK_WIDTH" "$GAMERUN_FALLBACK_HEIGHT"
}

run_game() {
  local mode="$1" prof="$2"
  shift 2

  case "$mode" in
    goldberg)
      export WINEDLLOVERRIDES="steam_api=n,steam_api64=n${WINEDLLOVERRIDES:+;$WINEDLLOVERRIDES}"
      ;;
    online-fix|fixed)
      export WINEDLLOVERRIDES="OnlineFix=n;OnlineFix64=n;SteamOverlay=n;SteamOverlay64=n;winmm=n,b;dnet=n;steam_api=n;steam_api64=n;winhttp=n,b${WINEDLLOVERRIDES:+;$WINEDLLOVERRIDES}"
      ;;
    scope)
      local res_w res_h in_w in_h gs_bin gs_filter gs_sharp
      local gs_args=()
      read -r res_w res_h < <(get_display_geometry)
      gs_bin="$(find_gamescope)"
      gs_filter="${GAMERUN_FILTER:-$GAMERUN_DEFAULT_FILTER}"
      gs_sharp="${GAMERUN_SHARPNESS:-$GAMERUN_DEFAULT_SHARPNESS}"
      in_w="$res_w"
      in_h="$res_h"
      if [ -n "${GAMERUN_RES:-}" ]; then
        if ! read -r in_w in_h < <(resolve_resolution "$GAMERUN_RES" "$res_w" "$res_h"); then
          echo "[-] gamerun: invalid resolution '$GAMERUN_RES' (expected preset like 720|1080|native or WxH)" >&2
          return 1
        fi
      fi
      if ! is_valid_filter "$gs_filter"; then
        echo "[-] gamerun: invalid gamescope filter '$gs_filter' (valid: fsr|nis|sgsr|linear|nearest|pixel)" >&2
        return 1
      fi
      if ! is_valid_sharpness "$gs_sharp"; then
        echo "[-] gamerun: invalid sharpness '$gs_sharp' (expected integer 0-20)" >&2
        return 1
      fi
      if [ "$in_w" -ne "$res_w" ] || [ "$in_h" -ne "$res_h" ]; then
        gs_args+=(-w "$in_w" -h "$in_h" -F "$gs_filter" --sharpness "$gs_sharp")
        echo "[*] launching game in gamescope (${in_w}x${in_h} -> ${res_w}x${res_h}, ${gs_filter} sharpness=${gs_sharp})"
      else
        echo "[*] launching game in gamescope (${res_w}x${res_h})"
      fi
      if [ "${GAMERUN_IMMEDIATE:-0}" = "1" ]; then
        gs_args+=(--immediate-flips)
      fi
      if [ -n "${GAMESCOPE_ARGS:-}" ]; then
        local extra_gs_args=()
        read -ra extra_gs_args <<< "$GAMESCOPE_ARGS"
        gs_args+=("${extra_gs_args[@]}")
      fi
      set -- "$gs_bin" -W "$res_w" -H "$res_h" -f ${gs_args[@]+"${gs_args[@]}"} -- "$@"
      ;;
    base|default|*)
      ;;
  esac

  if [ "${GAMERUN_MANGOHUD:-1}" = "1" ]; then
    export MANGOHUD=1
  else
    export MANGOHUD=0
    unset MANGOHUD 2>/dev/null || true
  fi

  echo "$prof" > "$target_prof_file" 2>/dev/null || true

  if [ "${GAMERUN_NO_GAMEMODE:-0}" = "1" ]; then
    echo "[*] launching game directly with profile '${prof^^}'"
    if can_run_ryzenadj; then
      start_watchdog "$prof" >/dev/null 2>&1 || true
      cleanup_direct() {
        stop_watchdog >/dev/null 2>&1 || true
        rm -f "$target_prof_file" 2>/dev/null || true
      }
      trap cleanup_direct INT TERM EXIT
      "$@"
      exit $?
    else
      exec "$@"
    fi
  else
    echo "[*] launching game under gamemode with profile '${prof^^}'"
    exec gamemoderun "$@"
  fi
}
