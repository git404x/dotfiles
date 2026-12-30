{ pkgs, ... }:

{
  fonts = {
    fontDir.enable = true;
    enableDefaultPackages = true;

    packages = with pkgs; [
      # core
      liberation_ttf
      inter
      roboto

      # terminal & icons
      nerd-fonts.jetbrains-mono
      font-awesome
      noto-fonts-color-emoji
    ];

    fontconfig.enable = true;
  };
}
