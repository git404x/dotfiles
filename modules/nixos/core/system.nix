{
  pkgs,
  timezone,
  locale,
  ...
}:

{
  # kernel
  boot.kernelPackages = pkgs.linuxPackages_cachyos-bore;
  boot.kernel.sysctl = {
    # REISUB only: R(4) + S(16) + U(32) + E/I(64) + B(128) = 244 (keeps log/dump/rtnice disabled)
    "kernel.sysrq" = 244;
    "vm.swappiness" = 180;
    "vm.page-cluster" = 0;
    "vm.watermark_boost_factor" = 0;
  };

  # bootloader
  boot.loader = {
    systemd-boot.enable = true;
    systemd-boot.consoleMode = "max";
    efi.canTouchEfiVariables = true;
    timeout = 2;
  };

  # memory
  zramSwap = {
    enable = true;
    memoryPercent = 150;
    algorithm = "zstd";
  };

  services.earlyoom = {
    enable = true;
    freeMemThreshold = 5;
    freeSwapThreshold = 10;
  };

  # Time & Locale
  time.timeZone = timezone;
  time.hardwareClockInLocalTime = true;
  i18n.defaultLocale = locale;

  # hardware services
  services.libinput.enable = true;
  services.printing.enable = true;

  # system services
  services.fstrim.enable = true;
  services.logind.settings.Login = {
    lidSwitch = "suspend";
    lidSwitchExternalPower = "suspend";
    HandlePowerKey = "ignore";
    HandlePowerKeyLongPress = "poweroff";
    RemoveIPC = "yes";
  };

  # configure keymap
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  environment.systemPackages = [ pkgs.util-linux ];
}
