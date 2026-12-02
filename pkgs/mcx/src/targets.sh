TARGET_NAMES=()
TARGET_PATHS=()
TARGET_MODES=()

add_target() {
  local name=$1 path=$2 mode=$3
  if [[ -d "$path" ]]; then
    TARGET_NAMES+=("$name")
    TARGET_PATHS+=("$path")
    TARGET_MODES+=("$mode")
  fi
}

discover_targets() {
  local user_home=$1 xdg_mc=$2
  local sys_mc="${MC_SYSTEM_DIR:-/var/lib/minecraft}"
  local dir name

  add_target ".minecraft (saves)" "$user_home/.minecraft" "SAVES"
  add_target ".minecraft (configs)" "$user_home/.minecraft" "CONFIGS"

  if [[ -d "$xdg_mc" ]]; then
    for dir in "$xdg_mc"/*; do
      [[ -d "$dir" ]] || continue
      name=$(basename "$dir")
      [[ "$name" == "backups" ]] && continue
      add_target "$name (server)" "$dir" "SERVER"
    done
  fi

  add_target "minecraft-server (user)" "$user_home/minecraft-server" "SERVER"

  if [[ -d "$sys_mc" ]]; then
    if [[ "$EUID" -eq 0 || (-r "$sys_mc" && -x "$sys_mc") ]]; then
      for dir in "$sys_mc"/*; do
        [[ -d "$dir" ]] || continue
        add_target "$(basename "$dir") (server)" "$dir" "SERVER"
      done
    else
      add_target "$sys_mc (requires sudo)" "$sys_mc" "SYSTEM"
    fi
  fi
}

target_needs_sudo() {
  local path=$1 mode=$2
  [[ "$EUID" -eq 0 ]] && return 1
  [[ "$mode" == "SYSTEM" ]] && return 0
  [[ ! -d "$path" ]] && return 1
  [[ ! -r "$path" || ! -x "$path" ]] && return 0

  case "$mode" in
  SAVES)
    [[ -d "$path/saves" ]] && [[ -n "$(find "$path/saves" -maxdepth 4 \( ! -readable -o \( -type d ! -executable \) \) -print -quit 2>/dev/null || true)" ]]
    ;;
  CONFIGS)
    { [[ -d "$path/config" ]] && [[ -n "$(find "$path/config" -maxdepth 4 \( ! -readable -o \( -type d ! -executable \) \) -print -quit 2>/dev/null || true)" ]]; } ||
      [[ -n "$(find "$path" -maxdepth 1 \( -name 'options*.txt' -o -name 'servers.dat' -o -name '*profiles*.json' -o -name 'usercache.json' \) ! -readable -print -quit 2>/dev/null || true)" ]]
    ;;
  SERVER)
    [[ -n "$(find "$path" -maxdepth 4 \( -path "$path/mods" -o -path "$path/cache" -o -path "$path/logs" -o -path "$path/crash-reports" -o -path "$path/libraries" -o -path "$path/versions" \) -prune -o \( ! -readable -o \( -type d ! -executable \) \) -print -quit 2>/dev/null || true)" ]]
    ;;
  esac
}
