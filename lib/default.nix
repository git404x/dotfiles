{ inputs, dotfiles }:
let
  mkPkgs =
    system:
    import inputs.nixpkgs {
      inherit system;
      config.allowUnfree = true;
      config.android_sdk.accept_license = true;
      overlays = [
        (import "${dotfiles}/pkgs/overlay.nix" { inherit inputs system; })
      ];
    };
in
{
  # NixOS System
  mkHost =
    {
      hostname ? "nix",
      username ? "user",
      timezone ? "Asia/Kolkata",
      locale ? "en_US.UTF-8",
      system ? "x86_64-linux",
      extraModules ? [ ],
      extraArgs ? { },
    }:
    inputs.nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = {
        inherit
          inputs
          dotfiles
          hostname
          username
          timezone
          locale
          ;
        hyprLib = import "${dotfiles}/lib/hyprLib.nix" { inherit (inputs.nixpkgs) lib; };
      }
      // extraArgs;
      modules = [
        { nixpkgs.pkgs = mkPkgs system; }
      ]
      ++ extraModules;
    };

  # home-manager profile
  mkHome =
    {
      username ? "user",
      hostname ? "nix",
      timezone ? "Asia/Kolkata",
      locale ? "en_US.UTF-8",
      system ? "x86_64-linux",
      extraModules ? [ ],
      extraArgs ? { },
    }:
    inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = mkPkgs system;
      extraSpecialArgs = {
        inherit
          inputs
          dotfiles
          hostname
          username
          timezone
          locale
          ;
        hyprLib = import "${dotfiles}/lib/hyprLib.nix" { inherit (inputs.nixpkgs) lib; };
      }
      // extraArgs;
      modules = [
        "${dotfiles}/modules/home/core/config.nix"
      ]
      ++ extraModules;
    };
}
