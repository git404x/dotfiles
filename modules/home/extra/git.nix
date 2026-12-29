_:

{
  programs.lazygit = {
    enable = true;
    package = null;
    settings = {
      confirmOnQuit = false;
      git.autoFetch = false;
    };
  };
}
