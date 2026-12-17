{
  callPackage,
  jail,
  fetchurl,
  wechat,
}:
callPackage ../../lib/jailed-desktop/package.nix {
  inherit jail;
  # The Wayback snapshot can serve the previous release; pin Tencent's object version.
  package = wechat.overrideAttrs (old: {
    src = fetchurl {
      name = "WeChatLinux_x86_64.deb";
      url = "${old.passthru.source.upstream.url}?versionId=${old.passthru.source.upstream."x-cos-version-id"}";
      inherit (old.passthru.source.src) hash;
    };
  });
  pname = "wechat-jailed";
  program = "wechat";
}
