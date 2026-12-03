#!/usr/bin/env bash
set -euo pipefail

MCX_VERSION="${MCX_VERSION:-unknown version}"
LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=ui.sh
source "$LIB_DIR/ui.sh"
# shellcheck source=targets.sh
source "$LIB_DIR/targets.sh"
# shellcheck source=test.sh
source "$LIB_DIR/test.sh"

DRY_RUN=0
RUN_TESTS=0

usage() {
  cat <<EOF
mcx $MCX_VERSION — Minecraft backup utility

Usage:
  mcx [options]

Options:
  -n, --dry-run   Simulate backup discovery and archive planning without writing to disk
  -t, --test      Run isolated /tmp self-test suite without modifying host state
  -h, --help      Show this help message
  -v, --version   Show version
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
  -n | --dry-run)
    DRY_RUN=1
    ;;
  -t | --test)
    RUN_TESTS=1
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  -v | --version)
    echo "mcx $MCX_VERSION"
    exit 0
    ;;
  *)
    ui_err "unknown option: $1"
    usage >&2
    exit 1
    ;;
  esac
  shift
done

if [[ "$RUN_TESTS" -eq 1 ]]; then
  mcx_run_self_tests
  exit $?
fi

for cmd in tar zstd; do
  command -v "$cmd" >/dev/null || {
    ui_err "'$cmd' missing!"
    exit 1
  }
done

HAS_PV=0
command -v pv >/dev/null && HAS_PV=1

if [[ -n "${SUDO_USER:-}" ]]; then
  S_USER="$SUDO_USER"
  U_HOME=$(getent passwd "$S_USER" | cut -d: -f6 || true)
  U_HOME="${U_HOME:-${HOME:-}}"
else
  S_USER="${USER:-$(id -un)}"
  U_HOME="${HOME:-$(getent passwd "$S_USER" | cut -d: -f6 || true)}"
fi
U_GRP=$(id -gn "$S_USER")

if [[ -n "${SUDO_USER:-}" && (-z "${XDG_DATA_HOME:-}" || "${XDG_DATA_HOME:-}" == "/root/"*) ]]; then
  B_BASE="$U_HOME/.local/share/minecraft"
else
  B_BASE="${XDG_DATA_HOME:-$U_HOME/.local/share}/minecraft"
fi
B_DEST="$B_BASE/backups"

discover_targets "$U_HOME" "$B_BASE"

[[ ${#TARGET_NAMES[@]} -eq 0 ]] && {
  ui_err "no dirs found!"
  exit 1
}

echo -e "${CYAN}${BOLD}[ backup targets ]${NC}"
for i in "${!TARGET_NAMES[@]}"; do
  echo -e "  ${YELLOW}$((i + 1))${NC}) ${TARGET_NAMES[$i]}"
done
echo -e "  ${YELLOW}$((${#TARGET_NAMES[@]} + 1))${NC}) all of the above"

echo -n -e "\n${BLUE}${BOLD}[➜] select option:${NC} "
read -r choice

SELECTED_IDX=()
if [[ "$choice" =~ ^[0-9]+$ ]]; then
  if [[ "$choice" -eq $((${#TARGET_NAMES[@]} + 1)) ]]; then
    SELECTED_IDX=("${!TARGET_NAMES[@]}")
  elif [[ "$choice" -ge 1 && "$choice" -le ${#TARGET_NAMES[@]} ]]; then
    SELECTED_IDX=($((choice - 1)))
  fi
fi

[[ ${#SELECTED_IDX[@]} -eq 0 ]] && {
  ui_err "invalid selection!"
  exit 1
}

need_sudo=()
for i in "${SELECTED_IDX[@]}"; do
  if target_needs_sudo "${TARGET_PATHS[$i]}" "${TARGET_MODES[$i]}"; then
    need_sudo+=("${TARGET_NAMES[$i]}")
  fi
done

if [[ ${#need_sudo[@]} -gt 0 ]]; then
  ui_warn "elevated permissions required for: ${BOLD}${need_sudo[*]}${NC}"
  command -v sudo >/dev/null || {
    ui_err "'sudo' not found; run as root."
    exit 1
  }
  echo -e "${BLUE}${BOLD}[➜]${NC} requesting sudo..."
  sudo_args=()
  [[ "$DRY_RUN" -eq 1 ]] && sudo_args+=("--dry-run")
  exec sudo "${MCX_BIN:-${BASH_SOURCE[0]}}" "${sudo_args[@]}"
fi

if [[ "$DRY_RUN" -eq 0 ]]; then
  mkdir -p "$B_DEST"
  [[ -n "${SUDO_USER:-}" && "$EUID" -eq 0 ]] && chown "$S_USER:$U_GRP" "$B_DEST" "$B_BASE" 2>/dev/null || true
  [[ -w "$B_DEST" ]] || {
    ui_err "cannot write to $B_DEST!"
    exit 1
  }
fi

[[ "$DRY_RUN" -eq 0 && "$HAS_PV" -eq 0 ]] && ui_warn "'pv' not found. percentage tracking disabled."

PROG_FILE=""
ERR_FILE=""
HAS_FAILURE=0
trap 'rm -f "$PROG_FILE" "$ERR_FILE"; ui_show_cursor' EXIT

DATE=$(date +'%Y-%m-%d_%H-%M-%S')

for i in "${SELECTED_IDX[@]}"; do
  name="${TARGET_NAMES[$i]}"
  src="${TARGET_PATHS[$i]}"
  mode="${TARGET_MODES[$i]}"

  safe_name=$(echo "$name" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g' | sed 's/^-//;s/-$//')
  DEST_FILE="$B_DEST/${safe_name}_${DATE}.tar.zst"

  [[ ! -d "$src" || ! -r "$src" ]] && {
    ui_err "cannot read $src. skipping..."
    HAS_FAILURE=1
    continue
  }

  EXCLUDES=()
  INCLUDES=()

  case "$mode" in
  SAVES)
    [[ -d "$src/saves" ]] && INCLUDES=("saves")
    ;;
  CONFIGS)
    EXCLUDES=("--exclude=sessions" "--exclude=crash_assistant" "--exclude=*.xwmc" "--exclude=*.outdated")
    while IFS= read -r -d '' item; do
      [[ -n "$item" && -e "$src/$item" ]] && INCLUDES+=("$item")
    done < <(cd "$src" && shopt -s nullglob && printf '%s\0' config options*.txt servers.dat *profiles*.json usercache.json)
    ;;
  SERVER)
    INCLUDES=(".")
    EXCLUDES=(
      "--exclude=mods" "--exclude=cache" "--exclude=logs"
      "--exclude=crash-reports" "--exclude=*.jar" "--exclude=plugins/spark/tmp"
      "--exclude=.fabric" "--exclude=.mixin.out" "--exclude=libraries" "--exclude=versions"
    )
    ;;
  esac

  [[ ${#INCLUDES[@]} -eq 0 ]] && {
    ui_warn "no data found in $src. skipping..."
    continue
  }

  if [[ "$DRY_RUN" -eq 1 ]]; then
    bytes=$(cd "$src" && du -sb -c "${INCLUDES[@]}" 2>/dev/null | awk 'END{print $1}' || echo "0")
    echo -e "${YELLOW}[dry-run]${NC} ${BOLD}$name${NC} ($mode)"
    echo -e "  src:      $src"
    echo -e "  dest:     $DEST_FILE"
    echo -e "  includes: ${INCLUDES[*]} (~${bytes} B uncompressed)"
    [[ ${#EXCLUDES[@]} -gt 0 ]] && echo -e "  excludes: ${EXCLUDES[*]}"
    continue
  fi

  PROG_FILE=$(mktemp)
  ERR_FILE=$(mktemp)

  (
    set -o pipefail
    cd "$src"
    if [[ "$HAS_PV" -eq 1 ]]; then
      bytes=$(du -sb -c "${INCLUDES[@]}" 2>/dev/null | awk 'END{print $1}' || echo "")
      pv_opt=("-n")
      [[ "$bytes" =~ ^[0-9]+$ ]] && pv_opt+=("-s" "$bytes")
      tar -cf - "${EXCLUDES[@]}" "${INCLUDES[@]}" 2>"$ERR_FILE" | pv "${pv_opt[@]}" 2>"$PROG_FILE" | zstd -T0 -10 >"$DEST_FILE"
    else
      tar -cf - "${EXCLUDES[@]}" "${INCLUDES[@]}" 2>"$ERR_FILE" | zstd -T0 -10 >"$DEST_FILE"
    fi
  ) &
  pid=$!

  ui_progress "$pid" "compressing $name..." "$PROG_FILE"
  EXIT_CODE=0
  wait "$pid" || EXIT_CODE=$?

  FILE_SIZE=$(stat -c %s "$DEST_FILE" 2>/dev/null || echo 0)

  if [[ "$EXIT_CODE" -ne 0 || "$FILE_SIZE" -lt 100 ]] || ! zstd -tq "$DEST_FILE" 2>>"$ERR_FILE"; then
    if [[ "$FILE_SIZE" -lt 100 && "$EXIT_CODE" -eq 0 ]]; then
      ui_warn "target directory is empty. skipping $name."
      rm -f "$DEST_FILE"
    elif [[ "$FILE_SIZE" -lt 100 ]] || ! zstd -tq "$DEST_FILE" 2>/dev/null; then
      ui_err "backup failed for $name!"
      [[ -s "$ERR_FILE" ]] && {
        echo -e "${YELLOW}details:${NC}"
        sed 's/^/  /' "$ERR_FILE"
      }
      echo -e "${RED}archive corrupt. deleting...${NC}"
      rm -f "$DEST_FILE"
      HAS_FAILURE=1
    else
      ui_warn "completed with minor warnings for $name!"
      [[ -s "$ERR_FILE" ]] && {
        echo -e "${YELLOW}details:${NC}"
        sed 's/^/  /' "$ERR_FILE"
      }
      [[ -n "${SUDO_USER:-}" && "$EUID" -eq 0 ]] && chown "$S_USER:$U_GRP" "$DEST_FILE" 2>/dev/null || true
      echo -e "${YELLOW}saved to $DEST_FILE${NC}"
    fi
  else
    [[ -n "${SUDO_USER:-}" && "$EUID" -eq 0 ]] && chown "$S_USER:$U_GRP" "$DEST_FILE" 2>/dev/null || true
    ui_ok "$DEST_FILE"
  fi

  rm -f "$PROG_FILE" "$ERR_FILE"
  PROG_FILE=""
  ERR_FILE=""
done

echo -e "\n${CYAN}${BOLD}[ finished ]${NC}"
exit "$HAS_FAILURE"
