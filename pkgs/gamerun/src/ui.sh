#!/usr/bin/env bash
# ui.sh - ANSI/TTY helpers, zero-flicker frame rendering, and shared telemetry collector

GAMERUN_WARN_PCT="${GAMERUN_WARN_PCT:-75}"
GAMERUN_CRIT_PCT="${GAMERUN_CRIT_PCT:-92}"
GAMERUN_TABLE_WIDTH="${GAMERUN_TABLE_WIDTH:-56}"

ui_init_colors() {
  if [ "${GAMERUN_COLOR:-}" = "1" ] || { [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != "dumb" ]; }; then
    C_RESET=$'\033[0m'
    C_BOLD=$'\033[1m'
    C_DIM=$'\033[2m'
    C_GREEN=$'\033[32m'
    C_YELLOW=$'\033[33m'
    C_RED=$'\033[31m'
    C_CYAN=$'\033[36m'
  else
    C_RESET=""
    C_BOLD=""
    C_DIM=""
    C_GREEN=""
    C_YELLOW=""
    C_RED=""
    C_CYAN=""
  fi
}

ui_tui_enter() {
  [ -t 1 ] || return 0
  printf '\033[?1049h\033[?25l\033[2J'
}

ui_tui_exit() {
  [ -t 1 ] || return 0
  printf '\033[?25h\033[?1049l'
}

# Writes a complete pre-rendered frame atomically without clearing the screen first.
# Erasing only line tails (\033[K) and remaining lines (\033[J) eliminates flicker on TTY & emulators.
ui_tui_paint() {
  local frame="$1" line out=""
  while IFS= read -r line; do
    out+="${line}"$'\033[K\n'
  done <<< "$frame"
  printf '\033[H%s\033[J' "$out"
}

ui_badge() {
  local text="$1" color="${2:-$C_DIM}"
  printf '%s[%s%s%s]%s' "$C_DIM" "$color" "$text" "${C_RESET}${C_DIM}" "$C_RESET"
}

ui_rule() {
  local width="${1:-$GAMERUN_TABLE_WIDTH}" line="" i
  for ((i = 0; i < width; i++)); do line+="-"; done
  printf '%s%s%s\n' "$C_DIM" "$line" "$C_RESET"
}

ui_pct() {
  local val="$1" lim="$2"
  awk -v v="$val" -v l="$lim" 'BEGIN {
    if (l <= 0) { printf "0"; exit }
    p = (v / l) * 100
    if (p < 0) p = 0
    printf "%.0f", p
  }'
}

ui_ratio_color() {
  local pct="$1"
  if [ "$pct" -ge "$GAMERUN_CRIT_PCT" ]; then
    printf '%s' "$C_RED"
  elif [ "$pct" -ge "$GAMERUN_WARN_PCT" ]; then
    printf '%s' "$C_YELLOW"
  else
    printf '%s' "$C_GREEN"
  fi
}

# Fixed-column ASCII row: plain widths computed outside ANSI escapes so alignment never drifts
ui_table_header() {
  printf '%s%-11s  %10s  %10s  %5s  %s%s\n' \
    "${C_BOLD}${C_CYAN}" "METRIC" "CURRENT" "LIMIT" "LOAD" "NOTE" "$C_RESET"
}

ui_table_row() {
  local metric="$1" cur="$2" lim="$3" pct="$4" note="$5" color="${6:-}"
  local pct_col pct_str
  pct_col="${color:-$(ui_ratio_color "$pct")}"
  pct_str="$(printf '%4d%%' "$pct")"
  printf '%-11s  %s%10s%s  %s%10s%s  %s%5s%s  %s%s%s\n' \
    "$metric" \
    "$C_BOLD" "$cur" "$C_RESET" \
    "$C_DIM" "$lim" "$C_RESET" \
    "$pct_col" "$pct_str" "$C_RESET" \
    "$C_DIM" "$note" "$C_RESET"
}

# Pure telemetry parser: emits "KEY val lim" lines from `ryzenadj -i` stdin
parse_ryzenadj_metrics() {
  awk -F'|' '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    {
      name = trim($2)
      num = $3 + 0
      if (name == "STAPM LIMIT")    lim["STAPM"] = num
      if (name == "STAPM VALUE")    val["STAPM"] = num
      if (name == "PPT LIMIT FAST") lim["FAST"]  = num
      if (name == "PPT VALUE FAST") val["FAST"]  = num
      if (name == "PPT LIMIT SLOW") lim["SLOW"]  = num
      if (name == "PPT VALUE SLOW") val["SLOW"]  = num
      if (name == "TDC LIMIT VDD")  lim["TDC"]   = num
      if (name == "TDC VALUE VDD")  val["TDC"]   = num
      if (name == "EDC LIMIT VDD")  lim["EDC"]   = num
      if (name == "EDC VALUE VDD")  val["EDC"]   = num
      if (name == "THM LIMIT CORE") lim["TCTL"]  = num
      if (name == "THM VALUE CORE") val["TCTL"]  = num
    }
    END {
      order = "STAPM FAST SLOW TDC EDC TCTL"
      n = split(order, keys, " ")
      for (i = 1; i <= n; i++) {
        k = keys[i]
        if (lim[k] > 0) printf "%s %.2f %.2f\n", k, val[k], lim[k]
      }
    }
  '
}

# Emits "active_mhz min_mhz max_mhz" from amdgpu pp_dpm_* sysfs node
read_drm_dpm_state() {
  local node="$1" drm_dir="${GAMERUN_DRM_DIR:-/sys/class/drm}" card path line mhz
  local active="" min_mhz="" max_mhz=""
  for card in "$drm_dir"/card[0-9]*; do
    path="$card/device/$node"
    [ -r "$path" ] || continue
    while read -r line; do
      if [[ "$line" =~ ([0-9]+)[Mm][Hh][Zz] ]]; then
        mhz="${BASH_REMATCH[1]}"
        if [ -z "$min_mhz" ] || [ "$mhz" -lt "$min_mhz" ]; then min_mhz="$mhz"; fi
        if [ -z "$max_mhz" ] || [ "$mhz" -gt "$max_mhz" ]; then max_mhz="$mhz"; fi
        [[ "$line" == *"*"* ]] && active="$mhz"
      fi
    done < "$path"
    if [ -n "$active" ]; then
      printf '%s %s %s\n' "$active" "$min_mhz" "$max_mhz"
      return 0
    fi
  done
  return 1
}

# Dynamically locates the acpitz thermal zone and its critical trip temperature
read_acpitz_thermal() {
  local tz_dir="${GAMERUN_THERMAL_DIR:-/sys/class/thermal}" tz tp crit_file temp="" crit=""
  for tz in "$tz_dir"/thermal_zone*; do
    [ -r "$tz/type" ] || continue
    [ "$(<"$tz/type")" = "acpitz" ] || continue
    [ -r "$tz/temp" ] && temp="$(<"$tz/temp")"
    for tp in "$tz"/trip_point_*_type; do
      [ -r "$tp" ] || continue
      if [ "$(<"$tp")" = "critical" ]; then
        crit_file="${tp%_type}_temp"
        [ -r "$crit_file" ] && crit="$(<"$crit_file")"
        break
      fi
    done
    if [ -n "$temp" ]; then
      printf '%d %d\n' "$((temp / 1000))" "$(( ${crit:-0} / 1000 ))"
      return 0
    fi
  done
  return 1
}

read_mem_summary() {
  free -m 2>/dev/null | awk '
    /^Mem:/  { mem_used = $3; mem_tot = $2 }
    /^Swap:/ { swp_used = $3; swp_tot = $2 }
    END { if (mem_tot > 0) printf "%d %d %d %d\n", mem_used, mem_tot, swp_used, swp_tot }
  '
}

# Shared telemetry collector populating global SNAP associative array.
# Reused identically by status, live watch, and telemetry logger.
collect_snapshot() {
  declare -gA SNAP=()
  local rbin pid="" wd_state="IDLE" active_prof="" smu_ok=0
  local raw_metrics="" key val lim
  local sclk_state="" mclk_state="" acpitz_info="" mem_info=""
  local alert_list=()

  rbin="$(find_ryzenadj)"
  can_run_ryzenadj && smu_ok=1

  if [ -f "$pid_file" ]; then
    pid="$(cat "$pid_file" 2>/dev/null || true)"
    [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null && wd_state="ACTIVE"
  fi
  if [ "$wd_state" = "ACTIVE" ]; then
    active_prof="$(cat "$prof_file" 2>/dev/null || get_default_profile)"
  else
    active_prof="$(cat "$prof_file" 2>/dev/null || get_idle_profile)"
  fi

  SNAP[ts]="$(date '+%H:%M:%S')"
  SNAP[iso_ts]="$(date '+%Y-%m-%dT%H:%M:%S%z')"
  SNAP[ryzenadj]="$rbin"
  SNAP[smu_ok]="$smu_ok"
  SNAP[smu_mode]="$( [ "$smu_ok" -eq 1 ] && echo "direct" || echo "sandbox" )"
  SNAP[wd_state]="$wd_state"
  SNAP[wd_pid]="${pid:-}"
  SNAP[profile]="$active_prof"

  if [ "$smu_ok" -eq 1 ]; then
    raw_metrics="$("$rbin" -i 2>/dev/null | parse_ryzenadj_metrics)"
    while read -r key val lim; do
      [ -n "$key" ] || continue
      SNAP["${key}_val"]="$val"
      SNAP["${key}_lim"]="$lim"
    done <<< "$raw_metrics"
  fi

  sclk_state="$(read_drm_dpm_state pp_dpm_sclk || true)"
  mclk_state="$(read_drm_dpm_state pp_dpm_mclk || true)"
  if [ -n "$sclk_state" ]; then
    read -r "SNAP[sclk_cur]" "SNAP[sclk_min]" "SNAP[sclk_max]" <<< "$sclk_state"
  fi
  if [ -n "$mclk_state" ]; then
    read -r "SNAP[mclk_cur]" "SNAP[mclk_min]" "SNAP[mclk_max]" <<< "$mclk_state"
  fi

  if acpitz_info="$(read_acpitz_thermal)"; then
    read -r "SNAP[acpitz_cur]" "SNAP[acpitz_crit]" <<< "$acpitz_info"
  fi

  if mem_info="$(read_mem_summary)" && [ -n "$mem_info" ]; then
    read -r "SNAP[ram_used]" "SNAP[ram_tot]" "SNAP[zram_used]" "SNAP[zram_tot]" <<< "$mem_info"
  fi

  if [ -n "${SNAP[TCTL_lim]:-}" ]; then
    [ "$(ui_pct "${SNAP[TCTL_val]}" "${SNAP[TCTL_lim]}")" -ge 99 ] && alert_list+=("THROTTLE")
  fi
  if [ -n "${SNAP[mclk_cur]:-}" ] && [ -n "${SNAP[mclk_min]:-}" ] && \
     [ -n "${SNAP[sclk_cur]:-}" ] && [ -n "${SNAP[sclk_min]:-}" ]; then
    if [ "${SNAP[mclk_cur]}" -eq "${SNAP[mclk_min]}" ] && [ "${SNAP[sclk_cur]}" -gt "${SNAP[sclk_min]}" ]; then
      alert_list+=("MCLK_LOW")
    fi
  fi
  if [ -n "${SNAP[acpitz_cur]:-}" ] && [ "${SNAP[acpitz_crit]:-0}" -gt 0 ]; then
    [ "$(ui_pct "${SNAP[acpitz_cur]}" "${SNAP[acpitz_crit]}")" -ge "$GAMERUN_CRIT_PCT" ] && alert_list+=("ACPITZ_HOT")
  fi
  if [ ${#alert_list[@]} -gt 0 ]; then
    local IFS=,
    SNAP[alerts]="${alert_list[*]}"
  else
    SNAP[alerts]="none"
  fi
}
