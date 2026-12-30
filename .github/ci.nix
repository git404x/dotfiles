let
  f = builtins.getFlake (toString ../.);
  nc = (import ../flake.nix).nixConfig or { };
  inherit (f.inputs.nixpkgs) lib;
  policy = builtins.fromJSON (builtins.readFile ./cache.json);

  defaultCache = lib.pipe (lib.last (nc.extra-substituters or [ ])) [
    (lib.removePrefix "https://")
    (lib.removePrefix "http://")
    (lib.splitString ".")
    builtins.head
  ];
  cache = policy.cache or defaultCache;
  runners = policy.runners or { };

  cacheArm64 = builtins.getEnv "CI_CACHE_ARM64" == "true";
  cacheAll = builtins.getEnv "CI_CACHE_ALL" == "true";
  cachedSystems = (policy.systems or [ ]) ++ lib.optionals cacheArm64 (policy.extraSystems or [ ]);

  entry =
    rawName: sys: target:
    let
      name = lib.toLower (builtins.replaceStrings [ "_" "." " " ] [ "-" "-" "-" ] rawName);
      skip = policy.skipTargets or [ ];
      cacheTarget = isCached sys && (cacheAll || !(builtins.elem name skip));
      isCached = s: builtins.elem s cachedSystems;
    in
    {
      inherit name target;
      system = sys;
      runner = runners.${sys} or "";
      cache = cacheTarget;
    };
in
{
  inherit cache;
  inherit (policy) pushFilter;

  all =
    (lib.mapAttrsToList (
      n: c:
      entry "nixos-${n}" c.pkgs.stdenv.hostPlatform.system
        "nixosConfigurations.${n}.config.system.build.toplevel"
    ) (f.nixosConfigurations or { }))
    ++ (lib.mapAttrsToList (
      n: c:
      entry "home-${n}" c.pkgs.stdenv.hostPlatform.system "homeConfigurations.${n}.activationPackage"
    ) (f.homeConfigurations or { }));

  iso = lib.concatLists (
    lib.mapAttrsToList (
      n: c:
      lib.optional ((c.config.system.build or { }) ? isoImage) (
        entry (
          if n == "iso" then "iso" else "iso-${n}"
        ) c.pkgs.stdenv.hostPlatform.system "nixosConfigurations.${n}.config.system.build.isoImage"
      )
    ) (f.nixosConfigurations or { })
  );
}
