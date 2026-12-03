let
  f = builtins.getFlake (toString ../.);
  inherit (f.inputs.nixpkgs) lib;

  runners = {
    x86_64-linux = "ubuntu-latest";
    aarch64-linux = "ubuntu-26.04-arm";
  };

  entry = name: sys: target: {
    inherit target;
    name = lib.toLower (builtins.replaceStrings [ "_" "." " " ] [ "-" "-" "-" ] name);
    system = sys;
    runner = runners.${sys} or "";
  };
in
{
  all =
    (lib.mapAttrsToList
      (
        n: c:
          entry "nixos-${n}" c.pkgs.stdenv.hostPlatform.system
            "nixosConfigurations.${n}.config.system.build.toplevel"
      )
      (f.nixosConfigurations or { }))
    ++ (lib.mapAttrsToList
      (
        n: c:
          entry "home-${n}" c.pkgs.stdenv.hostPlatform.system
            "homeConfigurations.${n}.activationPackage"
      )
      (f.homeConfigurations or { }));

  iso = lib.concatLists (
    lib.mapAttrsToList
      (
        n: c:
          lib.optional ((c.config.system.build or { }) ? isoImage) (
            entry (if n == "iso" then "iso" else "iso-${n}") c.pkgs.stdenv.hostPlatform.system
              "nixosConfigurations.${n}.config.system.build.isoImage"
          )
      )
      (f.nixosConfigurations or { })
  );
}
