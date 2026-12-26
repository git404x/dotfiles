{
  lib,
  inputs,
  pkgs,
  username,
  dotfiles,
  ...
}:
let
  serverConfig = {
    minRam = "1024M";
    maxRam = "2048M";
    regionSize = "8M";
  };
  packMods = pkgs.fetchPackwizModpack {
    url = "file://${inputs.nixium}/server/pack.toml";
    packHash = (builtins.fromJSON (builtins.readFile "${inputs.nixium}/versions.json")).server.hash;
  };
in
{

  # imports
  imports = [
    inputs.nix-minecraft.nixosModules.minecraft-servers
    "${dotfiles}/pkgs/gamerun/module.nix"
  ];
  nixpkgs.overlays = [ inputs.nix-minecraft.overlay ];

  # networking
  networking.firewall = {
    interfaces."tailscale0" = {
      allowedUDPPorts = [
        7776 # chaos theory versus query (reloaded)
        8888 # chaos theory versus game (reloaded)
        9100 # chaos theory coop query (enhancedscct)
        9103 # chaos theory coop game (enhancedscct)
        24454 # voicechat
        25566 # bedrock
      ];

      allowedTCPPorts = [
        25565 # mc
        25569 # mc
      ];
    };
  };

  services.minecraft-servers = {
    enable = true;
    eula = true;
    dataDir = "/var/lib/minecraft";

    servers = {

      arcade = {
        enable = true;
        autoStart = false;
        package = pkgs.purpurServers.purpur-26_2;
        jvmOpts = lib.concatStringsSep " " [
          "-Xms${serverConfig.minRam}"
          "-Xmx${serverConfig.maxRam}"
          "-XX:+UseZGC"
          "-XX:+ZGenerational"
          "-XX:+AlwaysPreTouch"
          "-XX:+UseCompactObjectHeaders"
          "-XX:+UseStringDeduplication"
          "-XX:AllocatePrefetchStyle=1"
        ];

        serverProperties = {
          # connection
          server-ip = "0.0.0.0";
          server-port = 25565;
          online-mode = false;

          # game-config
          motd = "[ARCADE] Reincarnated as a Block in Another World";
          view-distance = 6;
          simulation-distance = 4;
          max-players = 8;
          gamemode = "survival";
          difficulty = "normal";
        };
      };

      shin-sekai = {
        enable = true;
        autoStart = false;
        package = pkgs.fabricServers.fabric-26_1_2.override { jre_headless = pkgs.openjdk25_headless; };

        jvmOpts = lib.concatStringsSep " " [
          "-Xms${serverConfig.minRam}"
          "-Xmx${serverConfig.maxRam}"
          "-XX:+UseZGC"
          "-XX:+ZGenerational"
          "-XX:+UseCompactObjectHeaders"
          "-XX:+UseStringDeduplication"
          "-XX:AllocatePrefetchStyle=1"
        ];

        serverProperties = {
          # connection
          server-ip = "0.0.0.0";
          server-port = 25569;
          online-mode = false;

          # game-config
          motd = "[SURVIVAL] The Archives of the Paradise; The Hell";
          view-distance = 4;
          simulation-distance = 4;
          max-players = 6;
          gamemode = "survival";
          difficulty = "normal";
        };

        symlinks = {
          "mods" = "${packMods}/mods";
        };
      };
    };
  };

  programs.steam = {
    enable = true;
    extraCompatPackages = with pkgs; [
      proton-ge-bin
      proton-cachyos
    ];
  };

  services.gamerun = {
    enable = true;
    smu = "ryzen";
    hooks = true;
    gamescope.enable = true;
  };

  programs.gamemode = {
    enable = true;
    enableRenice = true;
    settings.general = {
      softrealtime = "off"; # 7.3.9-cachyos uses BORE, no SCHED_ISO
      renice = 10; # negated by gamemoded -> applies nice -10
      ioprio = 0; # best-effort highest I/O priority
      inhibit_screensaver = 1;
      desiredgov = "performance"; # paired with hardware.nix schedutil idle governor
    };
  };

  users.users.${username}.extraGroups = [ "gamemode" ];

  environment.systemPackages = with pkgs; [
    goldberg-emu
    heroic
    mcx
    mcrcon
    packwiz
    mrpack-install
    prism-launcher
    openjdk25
    mgba
    ppsspp
    pcsx2
    azahar
    cemu
    dolphin-emu
    moonlight-qt

    (retroarch.withCores (
      cores: with cores; [
        # nintendo
        mesen
        fceumm
        bsnes
        snes9x
        sameboy
        mgba
        mupen64plus
        melonds

        # sony
        swanstation
        beetle-psx-hw
        ppsspp

        # dolphin
        # citra
        # pcsx2
      ]
    ))

  ];
}
