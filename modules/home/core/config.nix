{
  lib,
  pkgs,
  username,
  ...
}:
{
  home = {
    username = lib.mkDefault username;
    homeDirectory = lib.mkDefault "/home/${username}";
    stateVersion = lib.mkDefault "24.05";
  };

  nix.package = pkgs.nix;
  programs.home-manager.enable = true;
}
