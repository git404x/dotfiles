# shellcheck shell=bash

mcx_run_self_tests() {
  local self_bin="${MCX_BIN:-$LIB_DIR/main.sh}"
  local tmp_root
  tmp_root="$(mktemp -d "${TMPDIR:-/tmp}/mcx-test.XXXXXX")"

  _test_cleanup() {
    chmod -R u+rwx "$tmp_root" 2>/dev/null || true
    rm -rf "$tmp_root"
  }
  trap _test_cleanup RETURN

  local passed=0
  _assert_eq() {
    local exp="$1" act="$2" msg="$3"
    if [[ "$exp" != "$act" ]]; then
      ui_err "test failed: $msg (expected='$exp', actual='$act')"
      return 1
    fi
    ((passed += 1))
  }

  _assert_has() {
    local hay="$1" needle="$2" msg="$3"
    if [[ "$hay" != *"$needle"* ]]; then
      ui_err "test failed: $msg (missing '$needle')"
      return 1
    fi
    ((passed += 1))
  }

  _assert_lacks() {
    local hay="$1" needle="$2" msg="$3"
    if [[ "$hay" == *"$needle"* ]]; then
      ui_err "test failed: $msg (unexpected '$needle')"
      return 1
    fi
    ((passed += 1))
  }

  local target_cmd=("$self_bin")
  [[ -x "$self_bin" ]] || target_cmd=(bash "$LIB_DIR/main.sh")

  ui_info "mcx --test (isolated: $tmp_root)"

  # 1. cli metadata checks
  local raw_ver wrap_ver help_out
  raw_ver="$(env -u MCX_VERSION bash "$LIB_DIR/main.sh" --version)"
  _assert_eq "mcx unknown version" "$raw_ver" "raw version fallback"

  wrap_ver="$("${target_cmd[@]}" --version)"
  _assert_has "$wrap_ver" "mcx " "cli --version output"

  help_out="$("${target_cmd[@]}" --help)"
  _assert_has "$help_out" "--dry-run" "cli --help documents dry-run"
  _assert_has "$help_out" "--test" "cli --help documents test"

  if "${target_cmd[@]}" --unknown-flag >/dev/null 2>&1; then
    ui_err "test failed: invalid flag returned 0"
    return 1
  fi
  ((passed += 1))

  # 2. empty workspace failure
  local empty_home="$tmp_root/empty"
  mkdir -p "$empty_home"
  if HOME="$empty_home" XDG_DATA_HOME="$empty_home/.local/share" MC_SYSTEM_DIR="$tmp_root/missing_sys" "${target_cmd[@]}" >/dev/null 2>&1; then
    ui_err "test failed: empty workspace should fail"
    return 1
  fi
  ((passed += 1))

  # 3. fixture tree for client, user server, and system server
  local h="$tmp_root/home" xdg="$tmp_root/home/.local/share" sys="$tmp_root/sys_mc"
  local srv="$xdg/minecraft/alpha" bdest="$xdg/minecraft/backups"
  mkdir -p \
    "$h/.minecraft/saves/world1" "$h/.minecraft/config" \
    "$h/.minecraft/sessions" "$h/.minecraft/crash_assistant" \
    "$srv/world" "$srv/mods" "$srv/cache" "$srv/logs" \
    "$srv/crash-reports" "$srv/libraries" "$srv/versions" \
    "$srv/.fabric" "$srv/.mixin.out" "$srv/plugins/spark/tmp" \
    "$sys/realm"

  printf 'level\n' >"$h/.minecraft/saves/world1/level.dat"
  printf 'lang=en\n' >"$h/.minecraft/options.txt"
  printf 'k=v\n' >"$h/.minecraft/config/mod.toml"
  printf 'tok\n' >"$h/.minecraft/sessions/secret"
  printf 'err\n' >"$h/.minecraft/crash_assistant/c.log"
  : >"$h/.minecraft/ignore.xwmc"
  : >"$h/.minecraft/ignore.outdated"

  printf 'motd=test\n' >"$srv/server.properties"
  printf 'data\n' >"$srv/world/level.dat"
  printf 'jar\n' >"$srv/server.jar"
  printf 'mod\n' >"$srv/mods/mod.jar"
  printf 'log\n' >"$srv/logs/latest.log"
  printf 'tmp\n' >"$srv/plugins/spark/tmp/s.tmp"

  # 4. dry-run leaves zero disk changes
  local dry_out
  dry_out="$(printf '5\n' | HOME="$h" XDG_DATA_HOME="$xdg" MC_SYSTEM_DIR="$sys" "${target_cmd[@]}" --dry-run)"
  _assert_has "$dry_out" "[dry-run]" "dry-run reports planned archives"
  if [[ -e "$bdest" ]]; then
    ui_err "test failed: dry-run created $bdest on disk"
    return 1
  fi
  ((passed += 1))

  # 5. full backup + zstd verification + exclude rules
  printf '5\n' | HOME="$h" XDG_DATA_HOME="$xdg" MC_SYSTEM_DIR="$sys" "${target_cmd[@]}" >/dev/null

  local saves_arc configs_arc srv_arc
  saves_arc="$(compgen -G "$bdest/minecraft-saves_*.tar.zst" | head -n 1 || true)"
  configs_arc="$(compgen -G "$bdest/minecraft-configs_*.tar.zst" | head -n 1 || true)"
  srv_arc="$(compgen -G "$bdest/alpha-server_*.tar.zst" | head -n 1 || true)"

  for a in "$saves_arc" "$configs_arc" "$srv_arc"; do
    [[ -s "$a" ]] || { ui_err "test failed: missing archive $a"; return 1; }
    zstd -tq "$a"
    ((passed += 1))
  done

  local saves_ls configs_ls srv_ls
  saves_ls="$(tar --zstd -tf "$saves_arc")"
  _assert_has "$saves_ls" "saves/world1/level.dat" "saves includes world"

  configs_ls="$(tar --zstd -tf "$configs_arc")"
  _assert_has "$configs_ls" "options.txt" "configs includes options.txt"
  _assert_has "$configs_ls" "config/mod.toml" "configs includes config/"
  _assert_lacks "$configs_ls" "sessions/" "configs excludes sessions"
  _assert_lacks "$configs_ls" "crash_assistant/" "configs excludes crash_assistant"
  _assert_lacks "$configs_ls" "ignore.xwmc" "configs excludes *.xwmc"
  _assert_lacks "$configs_ls" "ignore.outdated" "configs excludes *.outdated"

  srv_ls="$(tar --zstd -tf "$srv_arc")"
  _assert_has "$srv_ls" "./server.properties" "server includes server.properties"
  _assert_has "$srv_ls" "./world/level.dat" "server includes world"
  _assert_lacks "$srv_ls" "mods/" "server excludes mods"
  _assert_lacks "$srv_ls" "logs/" "server excludes logs"
  _assert_lacks "$srv_ls" "server.jar" "server excludes *.jar"
  _assert_lacks "$srv_ls" "plugins/spark/tmp" "server excludes spark/tmp"

  local bash_bin
  bash_bin="$(command -v bash)"

  # 6. permission & sudo escalation checks (non-root only)
  if [[ "$EUID" -ne 0 ]]; then
    local mock_bin="$tmp_root/mock_sudo"
    mkdir -p "$mock_bin"
    cat >"$mock_bin/sudo" <<EOF
#!$bash_bin
echo "MOCK_SUDO_ARGS:\$*"
exit 42
EOF
    chmod +x "$mock_bin/sudo"

    chmod 000 "$sys"
    local s_rc=0 s_out
    s_out="$(printf '4\n' | env PATH="$mock_bin:$PATH" HOME="$h" XDG_DATA_HOME="$xdg" MC_SYSTEM_DIR="$sys" "${target_cmd[@]}" --dry-run 2>&1)" || s_rc=$?
    chmod 755 "$sys"
    _assert_eq "42" "$s_rc" "unreadable MC_SYSTEM_DIR escalates via sudo"
    _assert_has "$s_out" "--dry-run" "sudo escalation preserves --dry-run flag"

    chmod 000 "$srv/world/level.dat"
    s_rc=0
    s_out="$(printf '3\n' | env PATH="$mock_bin:$PATH" HOME="$h" XDG_DATA_HOME="$xdg" MC_SYSTEM_DIR="$sys" "${target_cmd[@]}" 2>&1)" || s_rc=$?
    chmod 644 "$srv/world/level.dat"
    _assert_eq "42" "$s_rc" "unreadable world file escalates via sudo"

    chmod 500 "$bdest"
    if printf '3\n' | HOME="$h" XDG_DATA_HOME="$xdg" MC_SYSTEM_DIR="$sys" "${target_cmd[@]}" >/dev/null 2>&1; then
      chmod 755 "$bdest"
      ui_err "test failed: unwritable B_DEST succeeded"
      return 1
    fi
    chmod 755 "$bdest"
    ((passed += 1))
  fi

  # 7. corrupt pipeline cleanup & non-zero exit (raw script overrides tar in PATH)
  local bad_bin="$tmp_root/bad_tar"
  mkdir -p "$bad_bin"
  cat >"$bad_bin/tar" <<EOF
#!$bash_bin
exit 2
EOF
  chmod +x "$bad_bin/tar"
  rm -f "$bdest"/*.tar.zst

  local fail_rc=0 fail_out
  fail_out="$(printf '3\n' | env PATH="$bad_bin:$PATH" HOME="$h" XDG_DATA_HOME="$xdg" MC_SYSTEM_DIR="$sys" bash "$LIB_DIR/main.sh" 2>&1)" || fail_rc=$?
  [[ "$fail_rc" -ne 0 ]] || { ui_err "test failed: failed tar exited 0"; return 1; }
  ((passed += 1))
  _assert_has "$fail_out" "archive corrupt. deleting" "failed tar triggers cleanup"
  _assert_eq "" "$(compgen -G "$bdest/alpha-server_*.tar.zst" || true)" "corrupt archive removed"

  ui_ok "mcx self-test passed ($passed assertions)"
}
