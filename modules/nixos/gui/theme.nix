{
  dotfiles,
  lib,
  ...
}:

{
  imports = [
    "${dotfiles}/modules/stylix.nix"
  ];

  stylix.targets = {
    console.enable = true;
    gtk.enable = true;
    qt = {
      enable = true;
      platform = lib.mkForce "qtct";
    };
    # avoid rebuilding gnome-shell / gdm / gtksourceview / papers from source on palette edits
    gnome.enable = false;
    gtksourceview.enable = false;
    nixos-icons.enable = false;
    # fix broken kmscon
    kmscon.enable = false;
  };

  qt.style = lib.mkForce "kvantum";
}
