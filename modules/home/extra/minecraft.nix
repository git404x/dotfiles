{
  pkgs,
  lib,
  inputs,
  config,
  ...
}:
let
  serverName = "shin-sekai";
  minRam = "1G";
  softRam = "3G";
  maxRam = "4G";
  rconPass = "s3ka1";

  mcRoot = "${config.xdg.dataHome}/minecraft";
  serverDir = "${mcRoot}/${serverName}";
  serviceName = "minecraft-server-${serverName}";

  jre = pkgs.openjdk25_headless;

  mc-pkgs = import inputs.nixpkgs {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfree = true;
    overlays = [ inputs.nix-minecraft.overlay ];
  };

  serverPkg = mc-pkgs.fabricServers.fabric-26_1_2.override { jre_headless = jre; };

  packMods = mc-pkgs.fetchPackwizModpack {
    url = "file://${inputs.nixium}/server/pack.toml";
    packHash = (builtins.fromJSON (builtins.readFile "${inputs.nixium}/versions.json")).server.hash;
  };

  propertiesFormat = pkgs.formats.keyValue { };
  serverProperties = propertiesFormat.generate "${serverName}-server.properties" {
    server-ip = "0.0.0.0";
    server-port = 25565;
    online-mode = false;
    white-list = true;
    enforce-whitelist = true;
    motd = "[ERROR] The Archives of the Paradise; The Hell";
    view-distance = 16;
    simulation-distance = 8;
    pause-when-empty-seconds = 300;
    "enable-rcon" = true;
    "rcon.port" = 25575;
    "rcon.password" = rconPass;
    max-players = 12;
    gamemode = "survival";
    difficulty = "normal";
  };
in
{
  home.packages = with pkgs; [
    jre
    serverPkg
    mcrcon
    mcx
  ];

  home.file = {
    "${serverDir}/eula.txt".text = "eula=true";
    "${serverDir}/mods".source = "${packMods}/mods";
    minecraft.source = config.lib.file.mkOutOfStoreSymlink mcRoot;
  };

  systemd.user.services.${serviceName} = {
    Unit = {
      Description = "Minecraft Server (${serverName})";
      After = [ "network.target" ];
    };
    Service = {
      Type = "simple";
      WorkingDirectory = serverDir;

      ExecStartPre = "${pkgs.coreutils}/bin/install -Dm 644 ${serverProperties} ${serverDir}/server.properties";
      ExecStart = lib.escapeShellArgs [
        "${serverPkg}/bin/minecraft-server"
        "-Xms${minRam}"
        "-Xmx${maxRam}"
        "-XX:SoftMaxHeapSize=${softRam}"
        "-XX:+UseZGC"
        "-XX:+UseCompactObjectHeaders"
        "-XX:+UseStringDeduplication"
        "-XX:ZUncommitDelay=120"
        "-XX:+DisableExplicitGC"
      ];

      TimeoutStopSec = "90s";
      Restart = "on-failure";
      RestartSec = "10s";
    };
  };

  home.shellAliases = {
    mc-start = "systemctl --user start ${serviceName}";
    mc-stop = "systemctl --user stop ${serviceName}";
    mc-restart = "systemctl --user restart ${serviceName}";
    mc-status = "systemctl --user status ${serviceName}";
    mc-log = "journalctl --user -fu ${serviceName}";
    mc-console = "mcrcon -p ${rconPass}";
  };
}
