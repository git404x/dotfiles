{ pkgs, dotfiles, ... }:

{
  stylix = {
    enable = true;
    autoEnable = true;
    enableReleaseChecks = false;

    # Gruvbox Dark tuned for 1366x768 TN panel: deep charcoal base without
    # pure-#000000 crushing, clear surface separation, warm muted accents
    base16Scheme = {
      base00 = "#0E0D0C";
      base01 = "#1A1715";
      base02 = "#2D2722";
      base03 = "#665C54";
      base04 = "#A89984";
      base05 = "#E2CCA9";
      base06 = "#EBDBB2";
      base07 = "#FBF1C7";
      base08 = "#EA6962";
      base09 = "#E78A4E";
      base0A = "#D8A657";
      base0B = "#A9B665";
      base0C = "#89B482";
      base0D = "#7DAEA3";
      base0E = "#D3869B";
      base0F = "#BD6F3E";
    };

    polarity = "dark";
    image = "${dotfiles}/backgrounds/default.jpg";

    opacity = {
      terminal = 0.91;
      popups = 0.78;
    };

    fonts = {
      serif = {
        package = pkgs.liberation_ttf;
        name = "Liberation Serif";
      };
      sansSerif = {
        package = pkgs.inter;
        name = "Inter";
      };
      monospace = {
        package = pkgs.nerd-fonts.jetbrains-mono;
        name = "JetBrainsMono Nerd Font Mono";
      };
      emoji = {
        package = pkgs.noto-fonts-color-emoji;
        name = "Noto Color Emoji";
      };
      sizes = {
        terminal = 11;
        applications = 12;
        desktop = 12;
        popups = 14;
      };
    };

    cursor = {
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
      size = 24;
    };

    icons = {
      enable = true;
      package = pkgs.papirus-icon-theme;
      dark = "Papirus-Dark";
      light = "Papirus-Light";
    };

  };
}
