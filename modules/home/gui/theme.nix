{ config, dotfiles, ... }:

let
  c = config.lib.stylix.colors;
  mkQtColors =
    { fg, hl, hlText }:
    [
      "#ff${fg}"
      "#ff${c.base02}"
      "#ff${c.base03}"
      "#ff${c.base02}"
      "#ff${c.base00}"
      "#ff${c.base01}"
      "#ff${fg}"
      "#ff${c.base07}"
      "#ff${fg}"
      "#ff${c.base00}"
      "#ff${c.base01}"
      "#ff${c.base00}"
      "#ff${hl}"
      "#ff${hlText}"
      "#ff${c.base0D}"
      "#ff${c.base0E}"
      "#ff${c.base01}"
      "#ff${fg}"
      "#ff${c.base01}"
      "#ff${fg}"
      "#80${c.base04}"
    ];
  activeColors = builtins.concatStringsSep ", " (mkQtColors {
    fg = c.base05;
    hl = c.base0D;
    hlText = c.base00;
  });
  disabledColors = builtins.concatStringsSep ", " (mkQtColors {
    fg = c.base03;
    hl = c.base02;
    hlText = c.base04;
  });
  qtPaletteText = ''
    [ColorScheme]
    active_colors=${activeColors}
    disabled_colors=${disabledColors}
    inactive_colors=${activeColors}
  '';
in
{
  imports = [
    "${dotfiles}/modules/stylix.nix"
  ];

  stylix.targets = {
    qt = {
      enable = true;
      standardDialogs = "xdgdesktopportal";
    };
    hyprland.enable = false;
    hyprlock.enable = false;
    waybar.enable = false;
    neovim.enable = false;
    rofi.enable = false;
  };

  gtk = {
    gtk3.extraConfig.gtk-application-prefer-dark-theme = true;
    gtk4.extraConfig.gtk-application-prefer-dark-theme = true;
  };

  xdg.configFile = {
    "qt5ct/colors/stylix.conf".text = qtPaletteText;
    "qt6ct/colors/stylix.conf".text = qtPaletteText;
  };

  qt = {
    qt5ctSettings.Appearance.color_scheme_path = "${config.xdg.configHome}/qt5ct/colors/stylix.conf";
    qt6ctSettings.Appearance.color_scheme_path = "${config.xdg.configHome}/qt6ct/colors/stylix.conf";
  };

  home.pointerCursor.enable = true;
}
