{ dotfiles, ... }:

{
  imports = [
    "${dotfiles}/modules/stylix.nix"
  ];

  stylix.targets = {
    qt.enable = true;
    hyprland.enable = false;
    hyprlock.enable = false;
    waybar.enable = false;
    neovim.enable = false;
    rofi.enable = false;
  };

  # suppress deprecation warn
  home.pointerCursor.enable = true;
}
