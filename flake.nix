{
  description = "git404x nixos configuration";

  nixConfig = {
    extra-substituters = [
      "https://hyprland.cachix.org"
      "https://nix-community.cachix.org"
      "https://nyx-cache.chaotic.cx/"
      "https://zenix.cachix.org"
      "https://git404x-dotfiles.cachix.org"
    ];
    extra-trusted-public-keys = [
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "nyx-cache.chaotic.cx:dJxTrgMC3V3cFfyIiBQDQorG6k1LsqurH/srpMSq7qk="
      "zenix.cachix.org-1:XIEPazmpBbwqrKQ4s81YFRX+79FAkbkLrw5eVHrZi48="
      "git404x-dotfiles.cachix.org-1:LRBnrDoxA1OGdwGHgr2ecJY16Kq3KhzGObQEZf4qTjY="
    ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    chaotic.url = "github:chaotic-cx/nyx/nyxpkgs-unstable"; # IMPORTANT

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    programs-db = {
      url = "github:wamserma/flake-programs-sqlite";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprland.url = "github:hyprwm/Hyprland";
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    nix-minecraft = {
      url = "github:Infinidoge/nix-minecraft";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    craftix = {
      url = "github:git404x/craftix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nix-minecraft.follows = "nix-minecraft";
    };

    zenix = {
      url = "github:git404x/zenix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    yazi-plugins = {
      url = "github:yazi-rs/plugins";
      flake = false;
    };
  };

  outputs =
    inputs@{ self, flake-parts, ... }:

    let
      dotfiles = self;
      lib = import "${dotfiles}/lib" { inherit inputs dotfiles; };
    in

    flake-parts.lib.mkFlake { inherit inputs; } {

      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      perSystem =
        { pkgs, ... }:
        {
          formatter = pkgs.nixfmt-tree;
        };

      flake = {
        nixosConfigurations = {

          vivobook = lib.mkHost {
            hostname = "vivobook";
            username = "px";
            extraModules = [
              inputs.chaotic.nixosModules.default
              inputs.stylix.nixosModules.default
              inputs.nix-flatpak.nixosModules.nix-flatpak
              inputs.zenix.nixosModules.default
              "${dotfiles}/hosts/vivobook/configuration.nix"
              "${dotfiles}/hosts/vivobook/hardware.nix"
            ];
          };

          iso = lib.mkHost {
            extraModules = [
              inputs.zenix.nixosModules.default
              "${inputs.nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
              "${dotfiles}/hosts/iso/configuration.nix"
            ];
          };
        };

        homeConfigurations = {

          "px" = lib.mkHome {
            username = "px";
            hostname = "vivobook";
            extraModules = [
              inputs.chaotic.homeModules.default
              inputs.stylix.homeModules.default
              inputs.zenix.homeModules.default
              "${dotfiles}/hosts/vivobook/home.nix"
            ];
          };

          "mac-air" = lib.mkHome {
            system = "aarch64-linux";
            username =
              let
                envUser = builtins.getEnv "USER";
              in
              if envUser != "" then envUser else "minecraft";
            hostname = "mac-air";
            extraModules = [
              inputs.zenix.homeModules.default
              "${dotfiles}/hosts/mac-air/home.nix"
            ];
          };
        };
      };
    };
}
