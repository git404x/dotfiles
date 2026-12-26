#!/usr/bin/env bash
# power.sh - APU power governor, ryzenadj control, and continuous watchdog daemon

runtime_dir="${XDG_RUNTIME_DIR:-/tmp}/gamerun"
mkdir -p "$runtime_dir" 2>/dev/null || true
pid_file="${runtime_dir}/watchdog.pid"
prof_file="${runtime_dir}/profile"
target_prof_file="${runtime_dir}/target_profile"
lock_file="${runtime_dir}/lock"
poll_interval="$(get_poll_interval)"

find_ryzenadj() {
  if [ -x "/run/wrappers/bin/ryzenadj" ]; then
    echo "/run/wrappers/bin/ryzenadj"
  else
    command -v ryzenadj 2>/dev/null || echo "ryzenadj"
  fi
}

can_run_ryzenadj() {
  local rbin
  rbin="$(find_ryzenadj)"
  [ -n "$rbin" ] && [ -x "$rbin" ] && "$rbin" -i >/dev/null 2>&1
}

apply_profile() {
  local prof="${1:-}"
  if ! is_valid_profile "$prof"; then
    echo "[-] gamerun: invalid profile '$prof'. valid: $(get_choices)" >&2
    return 1
  fi

  if ! can_run_ryzenadj; then
    echo "[*] gamerun: direct SMU hardware access restricted (sandbox / NO_NEW_PRIVS detected)" >&2
    echo "[*] hardware governor delegated to host GameMode service" >&2
    return 0
  fi

  local rbin stapm fast slow vrm vrmmax temp
  rbin="$(find_ryzenadj)"
  stapm=$(get_profile_field "$prof" "stapm")
  fast=$(get_profile_field "$prof" "fast")
  slow=$(get_profile_field "$prof" "slow")
  vrm=$(get_profile_field "$prof" "vrm")
  vrmmax=$(get_profile_field "$prof" "vrmmax")
  temp=$(get_profile_field "$prof" "temp")

  if "$rbin" \
    "--stapm-limit=$((stapm * 1000))" \
    "--fast-limit=$((fast * 1000))" \
    "--slow-limit=$((slow * 1000))" \
    "--vrm-current=$((vrm * 1000))" \
    "--vrmmax-current=$((vrmmax * 1000))" \
    "--tctl-temp=${temp}" >/dev/null 2>&1; then
    echo "[+] power profile applied: ${prof^^} (${stapm}W / ${temp}°C)"
    return 0
  else
    echo "[-] gamerun: failed applying limits via $rbin (check 'gamemode' group)" >&2
    return 1
  fi
}

_watchdog_cleanup() {
  local my_pid="$1"
  local cur_pid
  cur_pid=$(cat "$pid_file" 2>/dev/null || true)
  if [ -n "$cur_pid" ] && [ "$cur_pid" = "$my_pid" ]; then
    rm -f "$pid_file"
    apply_profile "$(get_idle_profile)" >/dev/null 2>&1 || true
  fi
}

_watchdog_loop() {
  local target_prof="$1"
  local my_pid="$BASHPID"

  trap '' HUP
  trap '_watchdog_cleanup "'"$my_pid"'"; exit 0' INT TERM EXIT

  echo "$my_pid" > "$pid_file"

  while [ -f "$pid_file" ]; do
    local active_pid
    active_pid=$(cat "$pid_file" 2>/dev/null || true)
    [ -n "$active_pid" ] && [ "$active_pid" != "$my_pid" ] && break

    if ! can_run_ryzenadj; then
      break
    fi

    local cur
    cur=$(cat "$prof_file" 2>/dev/null || echo "$target_prof")
    cur="${cur//[[:space:]]/}"

    if is_valid_profile "$cur"; then
      local rbin stapm fast slow vrm vrmmax temp
      rbin="$(find_ryzenadj)"
      stapm=$(get_profile_field "$cur" "stapm")
      fast=$(get_profile_field "$cur" "fast")
      slow=$(get_profile_field "$cur" "slow")
      vrm=$(get_profile_field "$cur" "vrm")
      vrmmax=$(get_profile_field "$cur" "vrmmax")
      temp=$(get_profile_field "$cur" "temp")

      "$rbin" \
        "--stapm-limit=$((stapm * 1000))" \
        "--fast-limit=$((fast * 1000))" \
        "--slow-limit=$((slow * 1000))" \
        "--vrm-current=$((vrm * 1000))" \
        "--vrmmax-current=$((vrmmax * 1000))" \
        "--tctl-temp=${temp}" >/dev/null 2>&1 || true
    fi
    sleep "$poll_interval"
  done
}

start_watchdog() {
  local prof="$1"
  if ! is_valid_profile "$prof"; then
    echo "[-] usage: gamerun power set <$(get_choices)>" >&2
    return 1
  fi

  exec 9>"$lock_file"
  flock -x 9

  if [ -f "$pid_file" ]; then
    local cur_pid cur_prof
    cur_pid=$(cat "$pid_file" 2>/dev/null || true)
    cur_prof=$(cat "$prof_file" 2>/dev/null || true)
    if [ -n "$cur_pid" ] && kill -0 "$cur_pid" 2>/dev/null && [ "$cur_prof" = "$prof" ]; then
      apply_profile "$prof" >/dev/null 2>&1 || true
      flock -u 9 && exec 9>&-
      return 0
    fi
  fi

  if [ -f "$pid_file" ]; then
    local old_pid
    old_pid=$(cat "$pid_file" 2>/dev/null || true)
    if [ -n "$old_pid" ] && kill -0 "$old_pid" 2>/dev/null; then
      kill -TERM "$old_pid" 2>/dev/null || true
      pkill -P "$old_pid" 2>/dev/null || true
      for _ in {1..20}; do
        kill -0 "$old_pid" 2>/dev/null || break
        sleep 0.05
      done
      kill -KILL "$old_pid" 2>/dev/null || true
    fi
    rm -f "$pid_file"
  fi

  echo "$prof" > "$prof_file"
  apply_profile "$prof"

  local self_bin="${GAMERUN_BIN:-$(readlink -f "$0")}"
  if command -v setsid >/dev/null 2>&1; then
    setsid "$self_bin" power daemon "$prof" <&- >/dev/null 2>&1 &
  else
    ( trap '' HUP; "$self_bin" power daemon "$prof" <&- >/dev/null 2>&1 & )
  fi

  local new_pid=""
  for _ in {1..25}; do
    if [ -f "$pid_file" ]; then
      new_pid=$(cat "$pid_file" 2>/dev/null || true)
      if [ -n "$new_pid" ] && kill -0 "$new_pid" 2>/dev/null; then
        break
      fi
    fi
    sleep 0.02
  done

  if [ -n "$new_pid" ] && kill -0 "$new_pid" 2>/dev/null; then
    echo "[+] started continuous power watchdog (PID: $new_pid, interval: ${poll_interval}s)"
  else
    echo "[-] failed to verify watchdog startup" >&2
  fi
  flock -u 9 && exec 9>&-
}

stop_watchdog() {
  exec 9>"$lock_file"
  flock -x 9

  if [ -f "$pid_file" ]; then
    local pid
    pid=$(cat "$pid_file" 2>/dev/null || true)
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      kill -TERM "$pid" 2>/dev/null || true
      pkill -P "$pid" 2>/dev/null || true
      for _ in {1..20}; do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.05
      done
      kill -KILL "$pid" 2>/dev/null || true
    fi
    rm -f "$pid_file"
  fi

  rm -f "$prof_file"
  local idle_prof
  idle_prof="$(get_idle_profile)"
  apply_profile "$idle_prof" >/dev/null 2>&1 || true
  echo "[+] power watchdog stopped. apu profile reset to ${idle_prof^^}."
  flock -u 9 && exec 9>&-
}

render_power_status() {
  local live_mode="${1:-0}" interval="${2:-1}"
  ui_init_colors
  collect_snapshot

  local badges="" alerts=""
  if [ "${SNAP[wd_state]}" = "ACTIVE" ]; then
    badges+="$(ui_badge "ACTIVE ${SNAP[wd_pid]} ${poll_interval}s" "${C_BOLD}${C_GREEN}") "
  else
    badges+="$(ui_badge "IDLE" "$C_YELLOW") "
  fi
  badges+="$(ui_badge "${SNAP[profile]}" "${C_BOLD}${C_CYAN}") "
  if [ "${SNAP[smu_ok]}" -eq 1 ]; then
    badges+="$(ui_badge "${SNAP[smu_mode]}" "$C_GREEN")"
  else
    badges+="$(ui_badge "${SNAP[smu_mode]}" "$C_YELLOW")"
  fi
  [ "$live_mode" -eq 1 ] && badges+=" $(ui_badge "${SNAP[ts]}" "$C_DIM")"

  if [ "${SNAP[alerts]}" != "none" ]; then
    local a
    IFS=, read -ra _alert_arr <<< "${SNAP[alerts]}"
    for a in "${_alert_arr[@]}"; do
      alerts+="$(ui_badge "${a//_/ }" "${C_BOLD}${C_RED}") "
    done
  fi

  printf '%sgamerun%s  %s' "$C_BOLD" "$C_RESET" "$badges"
  [ -n "$alerts" ] && printf '  %s' "${alerts% }"
  printf '\n\n'

  ui_table_header
  ui_rule

  local pct col
  if [ -n "${SNAP[STAPM_lim]:-}" ]; then
    pct="$(ui_pct "${SNAP[STAPM_val]}" "${SNAP[STAPM_lim]}")"
    ui_table_row "STAPM Power" "$(printf '%.1f W' "${SNAP[STAPM_val]}")" "$(printf '%.1f W' "${SNAP[STAPM_lim]}")" "$pct" "sustained pkg"
  fi
  if [ -n "${SNAP[SLOW_lim]:-}" ]; then
    pct="$(ui_pct "${SNAP[SLOW_val]}" "${SNAP[SLOW_lim]}")"
    ui_table_row "Slow PPT" "$(printf '%.1f W' "${SNAP[SLOW_val]}")" "$(printf '%.1f W' "${SNAP[SLOW_lim]}")" "$pct" "avg boost"
  fi
  if [ -n "${SNAP[FAST_lim]:-}" ]; then
    pct="$(ui_pct "${SNAP[FAST_val]}" "${SNAP[FAST_lim]}")"
    ui_table_row "Fast PPT" "$(printf '%.1f W' "${SNAP[FAST_val]}")" "$(printf '%.1f W' "${SNAP[FAST_lim]}")" "$pct" "short burst"
  fi
  if [ -n "${SNAP[TDC_lim]:-}" ]; then
    pct="$(ui_pct "${SNAP[TDC_val]}" "${SNAP[TDC_lim]}")"
    ui_table_row "VRM TDC" "$(printf '%.1f A' "${SNAP[TDC_val]}")" "$(printf '%.1f A' "${SNAP[TDC_lim]}")" "$pct" "sustained vrm"
  fi
  if [ -n "${SNAP[EDC_lim]:-}" ]; then
    pct="$(ui_pct "${SNAP[EDC_val]}" "${SNAP[EDC_lim]}")"
    ui_table_row "VRM EDC" "$(printf '%.1f A' "${SNAP[EDC_val]}")" "$(printf '%.1f A' "${SNAP[EDC_lim]}")" "$pct" "peak vrm"
  fi
  if [ -n "${SNAP[TCTL_lim]:-}" ]; then
    pct="$(ui_pct "${SNAP[TCTL_val]}" "${SNAP[TCTL_lim]}")"
    ui_table_row "Core Temp" "$(printf '%.1f C' "${SNAP[TCTL_val]}")" "$(printf '%.1f C' "${SNAP[TCTL_lim]}")" "$pct" "smu tctl"
  fi
  if [ -n "${SNAP[acpitz_cur]:-}" ]; then
    if [ "${SNAP[acpitz_crit]:-0}" -gt 0 ]; then
      pct="$(ui_pct "${SNAP[acpitz_cur]}" "${SNAP[acpitz_crit]}")"
      ui_table_row "ACPI Temp" "${SNAP[acpitz_cur]}.0 C" "${SNAP[acpitz_crit]}.0 C" "$pct" "bios kill trip"
    else
      ui_table_row "ACPI Temp" "${SNAP[acpitz_cur]}.0 C" "n/a" 0 "thermal zone" "$C_DIM"
    fi
  fi
  if [ -n "${SNAP[sclk_cur]:-}" ]; then
    pct="$(ui_pct "${SNAP[sclk_cur]}" "${SNAP[sclk_max]}")"
    col="$( [ "$pct" -ge 70 ] && printf '%s' "$C_GREEN" || printf '%s' "$C_CYAN" )"
    ui_table_row "GPU Clock" "${SNAP[sclk_cur]} MHz" "${SNAP[sclk_max]} MHz" "$pct" "sclk" "$col"
  fi
  if [ -n "${SNAP[mclk_cur]:-}" ]; then
    pct="$(ui_pct "${SNAP[mclk_cur]}" "${SNAP[mclk_max]}")"
    if [[ "${SNAP[alerts]}" == *"MCLK_LOW"* ]]; then
      col="$C_RED"
    elif [ "$pct" -ge 75 ]; then
      col="$C_GREEN"
    else
      col="$C_YELLOW"
    fi
    ui_table_row "Mem Clock" "${SNAP[mclk_cur]} MHz" "${SNAP[mclk_max]} MHz" "$pct" "mclk" "$col"
  fi
  if [ -n "${SNAP[ram_tot]:-}" ]; then
    pct="$(ui_pct "${SNAP[ram_used]}" "${SNAP[ram_tot]}")"
    ui_table_row "System RAM" "${SNAP[ram_used]} MiB" "${SNAP[ram_tot]} MiB" "$pct" "used/total"
  fi
  if [ -n "${SNAP[zram_tot]:-}" ] && [ "${SNAP[zram_tot]}" -gt 0 ]; then
    pct="$(ui_pct "${SNAP[zram_used]}" "${SNAP[zram_tot]}")"
    ui_table_row "ZRAM Swap" "${SNAP[zram_used]} MiB" "${SNAP[zram_tot]} MiB" "$pct" "compressed"
  fi

  ui_rule
  if [ "$live_mode" -eq 1 ]; then
    printf '%sq quit  |  Ctrl+C stop  |  interval %ss  |  ryzenadj %s%s\n' \
      "$C_DIM" "$interval" "${SNAP[smu_mode]}" "$C_RESET"
  fi
}

status_watchdog() {
  render_power_status 0 1
}

watch_status() {
  local interval="${1:-1}" key="" frame=""
  if ! [[ "$interval" =~ ^[0-9]+(\.[0-9]+)?$ ]] || [ -z "${interval//[0.]/}" ]; then
    echo "[-] invalid watch interval '$interval' (expected positive number of seconds)" >&2
    return 1
  fi
  if [ ! -t 1 ]; then
    render_power_status 0 "$interval"
    return 0
  fi
  trap 'ui_tui_exit' INT TERM EXIT
  ui_tui_enter
  while true; do
    # Render complete frame off-screen first, then paint atomically (zero flicker)
    frame="$(render_power_status 1 "$interval")"
    ui_tui_paint "$frame"
    if read -rsn1 -t "$interval" key 2>/dev/null; then
      [ "$key" = "q" ] || [ "$key" = "Q" ] && break
    fi
  done
  ui_tui_exit
  trap - INT TERM EXIT
}
