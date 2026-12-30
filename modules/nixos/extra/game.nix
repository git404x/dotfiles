{
  lib,
  inputs,
  pkgs,
  username,
  ...
}:
let
  serverConfig = {
    minRam = "1024M";
    maxRam = "2048M";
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
      proton-cachyos-bin_edge
    ];
  };

  services.gamerun = {
    enable = true;
    smu = "ryzen";
    hooks = true;
    gamescope.enable = true;
    profiles.presets = {
      cool = {
        stapm = 10;
        fast = 12;
        slow = 10;
        vrm = 25;
        vrmmax = 30;
        temp = 70;
        desc = "Quiet & cool low-power operation";
      };
      balanced = {
        stapm = 14;
        fast = 17;
        slow = 15;
        vrm = 30;
        vrmmax = 40;
        temp = 80;
        desc = "Everyday stock baseline (up to 80C)";
      };
      performance = {
        stapm = 17;
        fast = 21;
        slow = 18;
        vrm = 36;
        vrmmax = 46;
        temp = 90;
        desc = "Measured gaming sweet spot (keeps mclk high <90C)";
      };
      high = {
        stapm = 19;
        fast = 24;
        slow = 20;
        vrm = 38;
        vrmmax = 48;
        temp = 91;
        desc = "Higher sustained envelope (up to 91C)";
      };
      max = {
        stapm = 22;
        fast = 26;
        slow = 25;
        vrm = 40;
        vrmmax = 50;
        temp = 92;
        desc = "Post-repaste peak envelope (up to 92C; watch acpitz)";
      };
    };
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
