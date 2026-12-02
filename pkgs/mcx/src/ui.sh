if [[ -t 1 ]]; then
  RED='\033[1;31m'
  GREEN='\033[1;32m'
  YELLOW='\033[1;33m'
  BLUE='\033[1;34m'
  CYAN='\033[1;36m'
  NC='\033[0m'
  BOLD='\033[1m'
else
  RED=''
  GREEN=''
  YELLOW=''
  BLUE=''
  CYAN=''
  NC=''
  BOLD=''
fi

ui_ok() {
  echo -e "${GREEN}${BOLD}[✔ success]${NC} $1"
}

ui_info() {
  echo -e "${CYAN}${BOLD}[$1]${NC}"
}

ui_warn() {
  echo -e "${YELLOW}${BOLD}[⚠ warning]${NC} $1"
}

ui_err() {
  echo -e "${RED}${BOLD}[✖ error]${NC} $1" >&2
}

ui_show_cursor() {
  if [[ -t 1 ]]; then
    tput cnorm 2>/dev/null || true
  fi
}

ui_progress() {
  local pid=$1 msg=$2 prog=$3
  local frames=(
    "ᗧ · · · ·" " ᗧ · · · " "  ᗧ · ·  " "   ᗧ ·   " "    ᗧ    "
    "· · · · ᗤ" "· · · ᗤ  " "· · ᗤ    " "· ᗤ      "
  )

  if [[ -t 1 ]]; then
    tput civis 2>/dev/null || true
  fi
  while kill -0 "$pid" 2>/dev/null; do
    local f
    for f in "${frames[@]}"; do
      kill -0 "$pid" 2>/dev/null || break
      local pct="" val="" cols max txt="$msg"
      if [[ -f "$prog" ]]; then
        val=$(tail -n 1 "$prog" 2>/dev/null | tr -dc '0-9' || true)
        [[ -n "$val" ]] && pct="[${val}%] "
      fi
      cols=$(tput cols 2>/dev/null || echo 80)
      max=$((cols - 18 - ${#pct}))
      [[ ${#txt} -gt $max && $max -gt 3 ]] && txt="${txt:0:$((max - 3))}..."
      if [[ -t 1 ]]; then
        printf "\r\033[K${YELLOW}${BOLD}[ %s ]${NC} ${GREEN}%s${NC}${CYAN}%s${NC}" "$f" "$pct" "$txt"
      fi
      sleep 0.15
    done
  done
  if [[ -t 1 ]]; then
    printf "\r\033[K"
  fi
  ui_show_cursor
}
