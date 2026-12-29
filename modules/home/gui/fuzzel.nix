{
  config,
  lib,
  pkgs,
  ...
}:

let
  c = config.lib.stylix.colors;
in
{
  programs.fuzzel = {
    enable = true;
    settings = {
      main = {
        # behaviour
        terminal = "${pkgs.foot}/bin/foot -e";
        icons-enabled = "no";
        render-workers = 4;
        match-workers = 4;
        delayed-filter-ms = 0;
        delayed-filter-limit = 10000;
        fields = "filename,name,generic";
        password-character = "*";
        match-mode = "fzf";
        sort-result = "yes";
        match-counter = "yes";
        show-actions = "no";

        # interface
        prompt = ">> ";
        placeholder = "search";
        dpi-aware = "auto";
        use-bold = "yes";
        hide-before-typing = "no";

        # layout
        anchor = "center";
        x-margin = 10;
        y-margin = 10;
        lines = 8;
        width = 36;
        tabs = 8;
        "horizontal-pad" = 24;
        "vertical-pad" = 16;
        "inner-pad" = 8;

        # window
        layer = "overlay";
        "keyboard-focus" = "exclusive";
        "exit-on-keyboard-focus-loss" = "yes";
        "enable-mouse" = "yes";
      };

      colors = {
        selection = lib.mkForce "${c.base02}cc";
        border = lib.mkForce "${c.base03}cc";
      };

      dmenu = {
        mode = "text";
        "exit-immediately-if-empty" = "no";
      };

      border = {
        width = 1;
        radius = 8;
      };
    };
  };
}
