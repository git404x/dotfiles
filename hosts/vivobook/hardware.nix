{
  config,
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot = {
    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "ahci"
        "usb_storage"
        "sd_mod"
      ];
      kernelModules = [ "amdgpu" ];
      systemd.tpm2.enable = false;
    };
    kernelModules = [
      "kvm-amd"
      "ntsync"
    ];
    blacklistedKernelModules = [
      "asus_armoury"
      "tpm"
      "tpm_crb"
      "tpm_crb_acpi"
      "tpm_tis"
      "tpm_tis_core"
    ];

    # microcode patches and hardware workarounds
    kernelParams = [
      "amdgpu.noretry=0"
      # Cap at C1 and disable MWAIT idle: Zen 1 Raven Ridge C2 + MWAIT hangs cores/desktop
      "processor.max_cstate=1"
      "idle=nomwait"
      "amdgpu.sg_display=0"
      "iommu=pt"
      "initcall_blacklist=crb_acpi_driver_init,init_tis,tpm_tis_pnp_init"
      "module_blacklist=tpm,tpm_crb,tpm_crb_acpi,tpm_tis,tpm_tis_core"

      # APU shared graphics memory (GTT) safe ceiling
      # ~3.75GB (983040 * 4K pages) to prevent -ENOMEM context drops
      "ttm.pages_limit=983040"
      "ttm.page_pool_size=983040"

      # Override defaults for RAM + zram-only swap
      "transparent_hugepage=madvise"
      "zswap.enabled=0"
    ];
  };

  # scale dynamically at desktop idle; GameMode boosts to performance while gaming
  powerManagement.cpuFreqGovernor = "schedutil";

  # disable unconfigured power-profiles-daemon to prevent conflicts with ryzenadj
  services.power-profiles-daemon.enable = false;

  # tpm block
  systemd.tpm2.enable = false;

  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXROOT";
    fsType = "ext4";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/BOOT";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  swapDevices = [ ];

  # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
  # (the default) this is the recommended approach. When using systemd-networkd it's
  # still possible to use this option, but it's recommended to use it in conjunction
  # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
  networking.useDHCP = lib.mkDefault true;
  # networking.interfaces.enp2s0.useDHCP = lib.mkDefault true;
  # networking.interfaces.wlp1s0.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
