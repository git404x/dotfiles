#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -t 1 || -n "${GITHUB_ACTIONS:-}" ]]; then
  C_RED='\033[1;31m' C_GRN='\033[1;32m' C_YLW='\033[1;33m'
  C_BLU='\033[1;34m' C_CYN='\033[1;36m' C_RST='\033[0m'
else
  C_RED='' C_GRN='' C_YLW='' C_BLU='' C_CYN='' C_RST=''
fi

log_info() { echo -e "${C_CYN}==>${C_RST} ${C_BLU}$*${C_RST}"; }
log_ok()   { echo -e "${C_GRN}[ok]${C_RST} $*"; }
log_warn() { echo -e "${C_YLW}[skip]${C_RST} $*"; }
log_err()  { echo -e "${C_RED}[fail]${C_RST} $*" >&2; }

gh_out() {
  [[ -n "${GITHUB_OUTPUT:-}" ]] && printf '%s=%s\n' "$1" "$2" >> "$GITHUB_OUTPUT" || true
}

gh_env() {
  [[ -n "${GITHUB_ENV:-}" ]] && printf '%s=%s\n' "$1" "$2" >> "$GITHUB_ENV" || true
}

run_logged() {
  local log_name="$1"
  shift
  mkdir -p "$REPO_ROOT/logs"
  local rc=0
  "$@" 2>&1 | tee "$REPO_ROOT/logs/$log_name" || rc=${PIPESTATUS[0]}
  return "$rc"
}

validate_mode() {
  case "$1" in
  eval | cache | iso) ;;
  *)
    log_err "invalid mode '$1' (expected: eval | cache | iso)"
    exit 1
    ;;
  esac
}

cmd_discover() {
  local mode="${1:-eval}"
  validate_mode "$mode"
  cd "$REPO_ROOT"

  log_info "discovering flake targets (mode=$mode)..."
  local raw items skipped targets_json has_targets
  raw=$(nix eval --json --impure --file "$REPO_ROOT/.github/ci.nix")

  case "$mode" in
  eval)
    items=$(jq -c '[.all[], .iso[]] | map(if .runner == "" then .runner = "ubuntu-latest" else . end) | unique_by(.target)' <<< "$raw")
    ;;
  cache)
    items=$(jq -c '.all' <<< "$raw")
    ;;
  iso)
    items=$(jq -c '.iso' <<< "$raw")
    ;;
  esac

  skipped=$(jq -r '.[] | select(.runner == "") | "  - \(.name) (\(.system))"' <<< "$items")
  if [[ -n "$skipped" ]]; then
    log_warn "unsupported build architecture(s):"
    echo "$skipped"
  fi

  targets_json=$(jq -ce '{ include: [.[] | select(.runner != "")] }' <<< "$items")
  has_targets=$(jq -r 'if (.include | length) > 0 then "true" else "false" end' <<< "$targets_json")

  if [[ "$has_targets" == "true" ]]; then
    jq -r '.include[] | "  - \(.name) [\(.runner)]"' <<< "$targets_json"
    log_ok "discovered $(jq '.include | length' <<< "$targets_json") target(s)"
  else
    log_warn "no runnable targets found for mode=$mode"
  fi

  gh_out "targets" "$targets_json"
  gh_out "has_targets" "$has_targets"
}

cmd_run() {
  local mode="$1" name="$2" target="$3"
  validate_mode "$mode"
  cd "$REPO_ROOT"

  log_info "[$mode] $name -> .#$target"
  local rc=0
  case "$mode" in
  eval)
    run_logged "eval-${name}.log" nix eval --raw ".#${target}.drvPath" || rc=$?
    echo ""
    ;;
  cache | iso)
    run_logged "${mode}-${name}.log" nix build ".#${target}" -L || rc=$?
    ;;
  esac

  if [[ "$rc" -ne 0 ]]; then
    log_err "[$mode] $name failed (exit $rc)"
    [[ -n "${GITHUB_ACTIONS:-}" ]] && echo "::error title=${mode}/${name} failed::exit $rc"
    exit "$rc"
  fi

  if [[ "$mode" == "iso" ]]; then
    local iso_path build_date
    iso_path=$(compgen -G "result/iso/*.iso" | head -n 1 || true)
    [[ -s "$iso_path" ]] || { log_err "[iso] no .iso produced for $name"; exit 1; }
    build_date=$(date +'%Y.%m.%d')
    log_ok "[iso] artifact ready: $iso_path ($build_date)"
    gh_env "iso_path" "$iso_path"
    gh_env "build_date" "$build_date"
  fi

  log_ok "[$mode] $name passed"
}

cmd_prune_releases() {
  local keep="${1:-2}"
  [[ "$keep" =~ ^[1-9][0-9]*$ ]] || { log_err "invalid retention count: $keep"; exit 1; }
  command -v gh >/dev/null || { log_warn "'gh' cli missing; skipping release prune"; return 0; }

  log_info "pruning older releases (retaining last $keep)..."
  local releases old_tag
  if ! releases=$(gh release list --limit 50 --json tagName,createdAt); then
    log_warn "could not list releases; skipping prune"
    return 0
  fi

  while IFS= read -r old_tag; do
    [[ -n "$old_tag" ]] || continue
    log_warn "deleting obsolete release: $old_tag"
    gh release delete "$old_tag" --cleanup-tag -y || log_warn "could not delete $old_tag"
  done < <(jq -r --argjson keep "$keep" 'sort_by(.createdAt) | reverse | .[$keep:][].tagName' <<< "$releases")

  log_ok "release pruning complete"
}

usage() {
  cat <<'EOF'
usage: ci.sh <command> [args...]

commands:
  discover [eval|cache|iso]         discover runnable targets from .github/ci.nix
  run <eval|cache|iso> <name> <target>
                                    evaluate or build a target cleanly
  prune-releases [keep=2]           delete older releases leaving newest <keep> intact
EOF
}

case "${1:-}" in
discover)
  cmd_discover "${2:-eval}"
  ;;
run)
  [[ $# -eq 4 ]] || { usage >&2; exit 1; }
  cmd_run "$2" "$3" "$4"
  ;;
prune-releases)
  cmd_prune_releases "${2:-2}"
  ;;
-h | --help)
  usage
  ;;
*)
  log_err "unknown command: ${1:-<none>}"
  usage >&2
  exit 1
  ;;
esac
