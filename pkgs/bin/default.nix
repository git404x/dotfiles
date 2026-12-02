{ pkgs, ... }:

{
  nix-install = pkgs.writeShellApplication {
    name = "nix-install";
    runtimeInputs = with pkgs; [
      gum
      jq
      git
    ];
    text = builtins.readFile ./nix-install.sh;
  };

}
