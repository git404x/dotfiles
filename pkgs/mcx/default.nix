{
  lib,
  stdenvNoCC,
  bash,
  coreutils,
  findutils,
  gawk,
  getent,
  gnugrep,
  gnused,
  gnutar,
  makeWrapper,
  ncurses,
  pv,
  shellcheck,
  zstd,
}:

stdenvNoCC.mkDerivation rec {
  pname = "mcx";
  version = "1.0.0";
  src = ./.;

  nativeBuildInputs = [
    makeWrapper
    shellcheck
  ];

  doCheck = true;

  checkPhase = ''
    runHook preCheck
    shellcheck -x -s bash -P src src/main.sh
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 src/main.sh "$out/lib/mcx/main.sh"
    install -Dm644 src/ui.sh "$out/lib/mcx/ui.sh"
    install -Dm644 src/targets.sh "$out/lib/mcx/targets.sh"
    install -Dm644 src/test.sh "$out/lib/mcx/test.sh"

    makeWrapper "${lib.getExe bash}" "$out/bin/mcx" \
      --add-flags "$out/lib/mcx/main.sh" \
      --set MCX_VERSION "${version}" \
      --set MCX_BIN "$out/bin/mcx" \
      --prefix PATH : "${
        lib.makeBinPath [
          coreutils
          findutils
          gawk
          getent
          gnugrep
          gnused
          gnutar
          ncurses
          pv
          zstd
        ]
      }"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    tmp_home="$(mktemp -d)"
    trap 'rm -rf "$tmp_home"' EXIT
    HOME="$tmp_home" XDG_DATA_HOME="$tmp_home/.local/share" "$out/bin/mcx" --test
    runHook postInstallCheck
  '';

  meta = with lib; {
    description = "Minecraft backup utility";
    license = licenses.mit;
    maintainers = [
      {
        name = "git404x";
        github = "git404x";
      }
    ];
    platforms = platforms.linux;
    mainProgram = "mcx";
  };
}
