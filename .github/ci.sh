#!/usr/bin/env bash
set -euo pipefail

CI_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$CI_DIR/.." && pwd)"
CONFIG_FILE="${CI_CONFIG:-$CI_DIR/ci.json}"

if [[ -t 1 || -n "${GITHUB_ACTIONS:-}" ]]; then
  C_RED='\033[1;31m' C_GRN='\033[1;32m' C_YLW='\033[1;33m'
  C_BLU='\033[1;34m' C_CYN='\033[1;36m' C_RST='\033[0m'
else
  C_RED='' C_GRN='' C_YLW='' C_BLU='' C_CYN='' C_RST=''
fi

log_info() { echo -e "${C_CYN}==>${C_RST} ${C_BLU}$*${C_RST}"; }
log_ok()   { echo -e "${C_GRN}[ok]${C_RST} $*"; }
log_warn() { echo -e "${C_YLW}[warn]${C_RST} $*"; }
log_err()  { echo -e "${C_RED}[fail]${C_RST} $*" >&2; }

cfg_get() {
  local query="$1"
  [[ -f "$CONFIG_FILE" ]] || { log_err "missing config: $CONFIG_FILE"; exit 1; }
  jq -er "$query" "$CONFIG_FILE"
}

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
  local log_path="$REPO_ROOT/logs/$log_name"
  local rc=0

  "$@" 2>&1 | tee "$log_path" || rc=${PIPESTATUS[0]}
  return "$rc"
}

cmd_config() {
  local cachix push_filter iso_target
  cachix=$(cfg_get '.cachix')
  push_filter=$(cfg_get '.push_filter')
  iso_target=$(cfg_get '.iso_target')
  log_ok "config loaded (cachix=$cachix, iso=$iso_target)"
  gh_out "cachix" "$cachix"
  gh_out "push_filter" "$push_filter"
  gh_out "iso_target" "$iso_target"
}

cmd_discover() {
  cd "$REPO_ROOT"
  cmd_config
  local raw matrix

  log_info "discovering flake targets..."
  raw=$(CI_CONFIG="$CONFIG_FILE" nix eval --json --impure --expr '
    let
      f = builtins.getFlake (toString ./.);
      cfg = builtins.fromJSON (builtins.readFile (builtins.getEnv "CI_CONFIG"));
      mk = type: name: c:
        let sys = c.pkgs.stdenv.hostPlatform.system;
        in if builtins.hasAttr sys cfg.runners then {
          inherit type name;
          system = sys;
          runner = builtins.getAttr sys cfg.runners;
          target =
            if type == "NixOS" then
              "nixosConfigurations." + name + ".config.system.build.toplevel"
            else
              "homeConfigurations." + name + ".activationPackage";
        } else null;
    in
    builtins.filter (x: x != null) (
      (builtins.attrValues (builtins.mapAttrs (mk "NixOS") f.nixosConfigurations))
      ++ (builtins.attrValues (builtins.mapAttrs (mk "Home") f.homeConfigurations))
    )
  ')

  matrix=$(jq -ce '{ include: . } | select(.include | length > 0)' <<< "$raw")
  jq -r '.include[] | "  - \(.type)/\(.name) [\(.system) -> \(.runner)]"' <<< "$matrix"
  log_ok "matrix ready ($(jq '.include | length' <<< "$matrix") targets)"

  gh_out "targets" "$matrix"
}

cmd_target() {
  local mode="$1" type="$2" name="$3" target="$4"
  cd "$REPO_ROOT"
  log_info "[$mode] ${type}/${name} -> .#${target}"

  local rc=0
  case "$mode" in
  eval)
    run_logged "eval-${type}-${name}.log" nix eval --raw ".#${target}.drvPath" || rc=$?
    echo ""
    ;;
  build)
    run_logged "build-${type}-${name}.log" nix build ".#${target}" -L || rc=$?
    ;;
  esac

  if [[ "$rc" -ne 0 ]]; then
    log_err "[$mode] ${type}/${name} failed (exit $rc)"
    [[ -n "${GITHUB_ACTIONS:-}" ]] && echo "::error title=${type}/${name} ${mode} failed::exit $rc"
    exit "$rc"
  fi
  log_ok "[$mode] ${type}/${name} passed"
}

cmd_iso() {
  cd "$REPO_ROOT"
  local iso_target rc=0 iso_path build_date
  iso_target=$(cfg_get '.iso_target')
  log_info "[iso] building .#${iso_target}..."

  run_logged "build-iso.log" nix build ".#${iso_target}" -L || rc=$?
  if [[ "$rc" -ne 0 ]]; then
    log_err "[iso] build failed (exit $rc)"
    [[ -n "${GITHUB_ACTIONS:-}" ]] && echo "::error title=ISO build failed::exit $rc"
    exit "$rc"
  fi

  iso_path=$(compgen -G "result/iso/*.iso" | head -n 1 || true)
  [[ -s "$iso_path" ]] || { log_err "[iso] no .iso artifact found in result/iso/"; exit 1; }
  build_date=$(date +'%Y.%m.%d')

  log_ok "[iso] ready: $iso_path ($build_date)"
  gh_env "iso_path" "$iso_path"
  gh_env "build_date" "$build_date"
}

cmd_prune_releases() {
  log_info "pruning obsolete releases beyond latest..."
  local old_tag
  while IFS= read -r old_tag; do
    [[ -n "$old_tag" ]] || continue
    log_warn "deleting release/tag: $old_tag"
    gh release delete "$old_tag" --cleanup-tag -y || log_warn "failed deleting $old_tag"
  done < <(gh release list --limit 50 --json tagName -q '.[1:][].tagName' || true)
  log_ok "release pruning finished"
}

usage() {
  cat <<'EOF'
usage: ci.sh <command> [args...]

commands:
  config                       output cachix, push_filter, and iso_target from ci.json
  discover                     output targets matrix, cachix, and push_filter from ci.json
  eval <type> <name> <target>  evaluate target derivation (.drvPath)
  build <type> <name> <target> build target derivation
  iso                          build iso_target and export iso_path/build_date
  prune-releases               delete releases older than the latest tag
EOF
}

case "${1:-}" in
config)
  cmd_config
  ;;
discover)
  cmd_discover
  ;;
eval | build)
  [[ $# -eq 4 ]] || { usage >&2; exit 1; }
  cmd_target "$1" "$2" "$3" "$4"
  ;;
iso)
  cmd_iso
  ;;
prune-releases)
  cmd_prune_releases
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
