{
  dotfiles,
  ...
}:

{
  imports = [
    "${dotfiles}/modules/home/core"
    "${dotfiles}/modules/home/gui"
    "${dotfiles}/modules/home/extra"
  ];
}
