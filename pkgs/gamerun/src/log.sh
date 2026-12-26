#!/usr/bin/env bash
# log.sh - Robust telemetry logger writing structured TSV/CSV/KV logs to /tmp or custom path

LOG_FIELDS=(
  timestamp profile watchdog
  acpitz_c acpitz_crit_c tctl_c tctl_lim_c
  stapm_w stapm_lim_w slow_w slow_lim_w fast_w fast_lim_w
  tdc_a tdc_lim_a edc_a edc_lim_a
  sclk_mhz sclk_max_mhz mclk_mhz mclk_max_mhz
  ram_used_mib ram_tot_mib zram_used_mib zram_tot_mib
  alerts
)

_log_make_default_path() {
  local stamp
  stamp="$(date '+%Y%m%d-%H%M%S')"
  mktemp "/tmp/gamerun-${stamp}-XXXXXX.log"
}

_log_format_row() {
  local fmt="$1"
  local vals=(
    "${SNAP[iso_ts]:-}"
    "${SNAP[profile]:-}"
    "${SNAP[wd_state]:-}"
    "${SNAP[acpitz_cur]:-}" "${SNAP[acpitz_crit]:-}"
    "${SNAP[TCTL_val]:-}"   "${SNAP[TCTL_lim]:-}"
    "${SNAP[STAPM_val]:-}"  "${SNAP[STAPM_lim]:-}"
    "${SNAP[SLOW_val]:-}"   "${SNAP[SLOW_lim]:-}"
    "${SNAP[FAST_val]:-}"   "${SNAP[FAST_lim]:-}"
    "${SNAP[TDC_val]:-}"    "${SNAP[TDC_lim]:-}"
    "${SNAP[EDC_val]:-}"    "${SNAP[EDC_lim]:-}"
    "${SNAP[sclk_cur]:-}"   "${SNAP[sclk_max]:-}"
    "${SNAP[mclk_cur]:-}"   "${SNAP[mclk_max]:-}"
    "${SNAP[ram_used]:-}"   "${SNAP[ram_tot]:-}"
    "${SNAP[zram_used]:-}"  "${SNAP[zram_tot]:-}"
    "${SNAP[alerts]:-none}"
  )
  case "$fmt" in
    tsv)
      local IFS=$'\t'
      printf '%s\n' "${vals[*]}"
      ;;
    csv)
      local IFS=,
      printf '%s\n' "${vals[*]}"
      ;;
    kv)
      local i out=""
      for ((i = 0; i < ${#LOG_FIELDS[@]}; i++)); do
        out+="${LOG_FIELDS[$i]}=${vals[$i]} "
      done
      printf '%s\n' "${out% }"
      ;;
  esac
}

_log_write_header() {
  local path="$1" fmt="$2" interval="$3"
  {
    printf '# gamerun telemetry log v%s\n' "${GAMERUN_VERSION:-unknown}"
    printf '# started=%s interval=%ss format=%s host=%s kernel=%s\n' \
      "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$interval" "$fmt" \
      "$(uname -n 2>/dev/null || echo unknown)" "$(uname -r 2>/dev/null || echo unknown)"
    printf '# ryzenadj=%s smu_mode=%s\n' "${SNAP[ryzenadj]:-unknown}" "${SNAP[smu_mode]:-unknown}"
    case "$fmt" in
      tsv)
        local IFS=$'\t'
        printf '%s\n' "${LOG_FIELDS[*]}"
        ;;
      csv)
        local IFS=,
        printf '%s\n' "${LOG_FIELDS[*]}"
        ;;
    esac
  } > "$path"
}

_log_print_summary() {
  local path="$1" fmt="$2" samples="$3"
  [ "$samples" -gt 0 ] || { printf '[*] gamerun log: 0 samples written to %s\n' "$path"; return 0; }

  printf '\n[+] log saved: %s (%d samples)\n' "$path" "$samples"
  awk -v fmt="$fmt" '
    /^#/ { next }
    (fmt == "tsv" || fmt == "csv") && !seen_hdr { seen_hdr = 1; next }
    {
      if (fmt == "kv") {
        for (i = 1; i <= NF; i++) {
          split($i, kv, "=")
          f[kv[1]] = kv[2]
        }
        acp = f["acpitz_c"]; tctl = f["tctl_c"]; stapm = f["stapm_w"]
        slow = f["slow_w"]; edc = f["edc_a"]; sclk = f["sclk_mhz"]
        mclk = f["mclk_mhz"]; al = f["alerts"]
      } else {
        sep = (fmt == "csv") ? "," : "\t"
        split($0, c, sep)
        acp = c[4]; tctl = c[6]; stapm = c[8]
        slow = c[10]; edc = c[16]; sclk = c[18]
        mclk = c[20]; al = c[26]
      }
      n++
      if (tctl != "")  { tc = tctl + 0;  tcs += tc; if (n == 1 || tc > tcmx) tcmx = tc }
      if (acp != "")   { ac = acp + 0;   if (n == 1 || ac > acmx) acmx = ac }
      if (stapm != "") { st = stapm + 0; sts += st; if (n == 1 || st > stmx) stmx = st }
      if (slow != "")  { sl = slow + 0;  sls += sl; if (n == 1 || sl > slmx) slmx = sl }
      if (edc != "")   { ed = edc + 0;   if (n == 1 || ed > edmx) edmx = ed }
      if (sclk != "")  { sk = sclk + 0;  sks += sk }
      if (mclk != "")  { mk = mclk + 0;  if (n == 1 || mk < mkmn) mkmn = mk; if (n == 1 || mk > mkmx) mkmx = mk }
      if (al ~ /THROTTLE/) throt++
      if (al ~ /MCLK_LOW/) mlow++
    }
    END {
      if (n > 0) {
        printf "    thermal  tctl avg %.1fC / max %.1fC | acpitz max %.0fC\n", tcs/n, tcmx, acmx
        printf "    power    stapm avg %.1fW / max %.1fW | slow avg %.1fW / max %.1fW | edc max %.1fA\n", sts/n, stmx, sls/n, slmx, edmx
        printf "    clocks   sclk avg %.0fMHz | mclk %.0f..%.0fMHz\n", sks/n, mkmn, mkmx
        printf "    alerts   throttle=%d/%d | mclk_low=%d/%d\n", throt, n, mlow, n
      }
    }
  ' "$path"
}

run_telemetry_logger() {
  local out_path="" interval=2 duration=0 fmt="tsv" quiet=0

  while [ $# -gt 0 ]; do
    case "$1" in
      -o|--out|--output)
        shift
        if [ $# -eq 0 ] || [ -z "${1:-}" ]; then
          echo "[-] missing path for -o/--out" >&2
          return 1
        fi
        out_path="$1"
        shift
        ;;
      -i|--interval)
        shift
        if [ $# -eq 0 ] || ! [[ "${1:-}" =~ ^[0-9]+(\.[0-9]+)?$ ]] || [ -z "${1//[0.]/}" ]; then
          echo "[-] invalid interval '${1:-}' (expected positive seconds)" >&2
          return 1
        fi
        interval="$1"
        shift
        ;;
      -d|--duration)
        shift
        if [ $# -eq 0 ] || ! [[ "${1:-}" =~ ^[0-9]+$ ]]; then
          echo "[-] invalid duration '${1:-}' (expected non-negative integer seconds)" >&2
          return 1
        fi
        duration="$1"
        shift
        ;;
      --format)
        shift
        case "${1:-}" in
          tsv|csv|kv) fmt="$1" ;;
          *) echo "[-] invalid format '${1:-}' (expected: tsv|csv|kv)" >&2; return 1 ;;
        esac
        shift
        ;;
      -q|--quiet)
        quiet=1
        shift
        ;;
      -h|--help)
        cat <<EOF
Usage: gamerun log [options]
       gamerun power log [options]

Options:
  -o, --out <path>       Log file path (default: auto-generated /tmp/gamerun-*.log)
  -i, --interval <sec>   Sampling interval in seconds (default: 2)
  -d, --duration <sec>   Auto-stop after N seconds (default: 0, run until Ctrl+C)
  --format <tsv|csv|kv>  Output format (default: tsv)
  -q, --quiet            Suppress live per-sample stdout echo
EOF
        return 0
        ;;
      *)
        echo "[-] unknown log option '$1' (try: gamerun log --help)" >&2
        return 1
        ;;
    esac
  done

  if [ -z "$out_path" ]; then
    out_path="$(_log_make_default_path)"
  else
    mkdir -p "$(dirname "$out_path")"
  fi

  local stop_flag=0 samples=0 start_sec=$SECONDS line
  # shellcheck disable=SC2329
  _on_log_stop() { stop_flag=1; }
  trap '_on_log_stop' INT TERM

  collect_snapshot
  _log_write_header "$out_path" "$fmt" "$interval"
  printf '[*] logging to %s (format=%s, interval=%ss, stop=Ctrl+C)\n' "$out_path" "$fmt" "$interval"

  while [ "$stop_flag" -eq 0 ]; do
    [ "$samples" -gt 0 ] && collect_snapshot
    line="$(_log_format_row "$fmt")"
    printf '%s\n' "$line" >> "$out_path"
    samples=$((samples + 1))

    if [ "$quiet" -eq 0 ]; then
      printf '[%s] prof=%-11s tctl=%-5s acpitz=%-3sC sclk=%-4s mclk=%-4s stapm=%-5s edc=%-5s alerts=%s\n' \
        "${SNAP[ts]}" "${SNAP[profile]}" "${SNAP[TCTL_val]:-n/a}" "${SNAP[acpitz_cur]:-n/a}" \
        "${SNAP[sclk_cur]:-n/a}" "${SNAP[mclk_cur]:-n/a}" "${SNAP[STAPM_val]:-n/a}" \
        "${SNAP[EDC_val]:-n/a}" "${SNAP[alerts]}"
    fi

    if [ "$duration" -gt 0 ] && [ $((SECONDS - start_sec)) -ge "$duration" ]; then
      break
    fi
    sleep "$interval" || true
  done

  trap - INT TERM
  _log_print_summary "$out_path" "$fmt" "$samples"
}
