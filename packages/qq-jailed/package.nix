{
  callPackage,
  jail,
  pkgs,
  qq,
}:
callPackage ../../lib/jailed-desktop/package.nix {
  inherit jail;
  package = qq.overrideAttrs (old: {
    buildInputs =
      (old.buildInputs or [])
      ++ [
        (
          if pkgs ? nettle_3
          then pkgs.nettle_3
          else pkgs.nettle
        )
      ];
  });
  pname = "qq-jailed";
  program = "qq";
}
