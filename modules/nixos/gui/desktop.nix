{ inputs, pkgs, ... }:

let
  system = pkgs.stdenv.hostPlatform.system;
  hyprPkgs = inputs.hyprland.packages.${system};
in
{

  # Hyprland & desktop portals
  programs = {
    hyprland = {
      enable = true;
      xwayland.enable = true;
      package = hyprPkgs.hyprland;
      portalPackage = hyprPkgs.xdg-desktop-portal-hyprland;
    };
    dconf.enable = true;
    seahorse.enable = true;
  };

  services = {
    desktopManager.gnome.enable = true;
    gnome.gnome-keyring.enable = true;
    gvfs.enable = true;
    blueman.enable = true;
  };

  xdg.portal = {
    enable = true;
    xdgOpenUsePortal = true;
    config = {
      common = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [
          "gnome"
          "gtk"
        ];
      };
      hyprland = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.FileChooser" = [
          "gnome"
          "gtk"
        ];
      };
    };
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      pkgs.xdg-desktop-portal-gnome
    ];
  };

  # security services
  security.pam.services = {
    polkit.enable = true;
    login.enableGnomeKeyring = true;
    greetd.enableGnomeKeyring = true;
  };

  # environment vars
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
  };

  # system packages
  environment.systemPackages = with pkgs; [
    libnotify
    wlr-randr
    brightnessctl
    nautilus
    polkit_gnome
  ];
}
