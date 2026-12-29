{
  dotfiles,
  username,
  ...
}:

{

  imports = [
    "${dotfiles}/modules/home/core"
    "${dotfiles}/modules/home/gui"
    "${dotfiles}/modules/home/extra"
  ];

  home = {
    inherit username;
    homeDirectory = "/home/${username}";
    stateVersion = "24.05";
  };

}
