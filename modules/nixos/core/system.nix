{
  pkgs,
  timezone,
  locale,
  ...
}:

{
  # kernel
  boot = {
    kernelPackages = pkgs.linuxPackages_cachyos-bore;
    kernel.sysctl = {
      # REISUB only: R(4) + S(16) + U(32) + E/I(64) + B(128) = 244 (keeps log/dump/rtnice disabled)
      "kernel.sysrq" = 244;
      # Keep active game/Proton working set in RAM instead of thrashing zram prematurely
      "vm.swappiness" = 80;
      "vm.page-cluster" = 0;
      "vm.watermark_boost_factor" = 0;
    };

    # bootloader
    loader = {
      systemd-boot.enable = true;
      systemd-boot.consoleMode = "max";
      efi.canTouchEfiVariables = true;
      timeout = 2;
    };
  };

  # memory
  zramSwap = {
    enable = true;
    memoryPercent = 100;
    algorithm = "lz4";
  };

  # Time & Locale
  time = {
    timeZone = timezone;
    hardwareClockInLocalTime = true;
  };
  i18n.defaultLocale = locale;

  # system & hardware services
  services = {
    earlyoom = {
      enable = true;
      freeMemThreshold = 5;
      freeSwapThreshold = 10;
    };
    libinput.enable = true;
    printing.enable = true;
    fstrim.enable = true;
    logind.settings.Login = {
      lidSwitch = "suspend";
      lidSwitchExternalPower = "suspend";
      HandlePowerKey = "ignore";
      HandlePowerKeyLongPress = "poweroff";
      RemoveIPC = "yes";
    };
    xserver.xkb = {
      layout = "us";
      variant = "";
    };
  };

  environment.systemPackages = [ pkgs.util-linux ];
}
