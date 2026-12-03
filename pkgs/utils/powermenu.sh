#!/usr/bin/env bash
set -euo pipefail

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  echo "usage: powermenu"
  exit 0
fi

labels=(
  "󱅞  Lock"
  "󰒲  Suspend"
  "󰍃  Logout"
  "󰜉  Reboot"
  "󰐥  Shutdown"
)

idx=$(printf '%s\n' "${labels[@]}" |
  fuzzel --dmenu --index --lines "${#labels[@]}" --width 20 --prompt "Power > " || true)

[[ "$idx" =~ ^[0-9]+$ ]] || exit 0

case "$idx" in
  0) exec hyprlock ;;
  1) exec systemctl suspend ;;
  2) exec loginctl terminate-user "${USER:-$(id -un)}" ;;
  3) exec systemctl reboot ;;
  4) exec systemctl poweroff ;;
  *) exit 1 ;;
esac
