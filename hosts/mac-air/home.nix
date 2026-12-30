{
  dotfiles,
  config,
  ...
}:
{
  home.sessionPath = [ "${config.home.homeDirectory}/.local/bin" ];

  imports = [
    "${dotfiles}/modules/home/core/shell.nix"
    "${dotfiles}/modules/home/core/tmux.nix"
    "${dotfiles}/modules/home/extra/nvim.nix"
    "${dotfiles}/modules/home/extra/minecraft.nix"
  ];
}
