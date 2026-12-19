{
  lib,
  pkgs,
}: let
  pname = "mydouyin";
  version = "0.3.25";

  # MyGo loads these libraries through purego/dlopen.
  runtimeLibs = with pkgs; [
    alsa-lib
    cairo
    fontconfig
    gdk-pixbuf
    glib
    gtk-layer-shell
    gtk3
    harfbuzz
    libayatana-appindicator
    libepoxy
    libGL
    libpulseaudio
    libsecret
    libsoup_3
    libx11
    pango
    wayland
    webkitgtk_4_1
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
  ];
in
  pkgs.stdenvNoCC.mkDerivation {
    inherit pname version;

    src = pkgs.fetchurl {
      url = "https://github.com/margbug01/MyDouyin/releases/download/v${version}/mydouyin_${version}_amd64.deb";
      hash = "sha256-hzIcDD9jdWHXsGYXRVLZRKYBlj2QsQIbqR9rK4aMhwQ=";
    };

    nativeBuildInputs = with pkgs; [
      autoPatchelfHook
      desktop-file-utils
      dpkg
      makeWrapper
      wrapGAppsHook3
    ];
    buildInputs =
      runtimeLibs
      ++ (with pkgs; [
        adwaita-icon-theme
        glib-networking
        gsettings-desktop-schemas
        gst_all_1.gst-plugins-good
        gst_all_1.gst-plugins-bad
        gst_all_1.gst-plugins-ugly
        gst_all_1.gst-libav
      ]);

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    dontWrapGApps = true;
    doInstallCheck = true;

    unpackPhase = ''
      runHook preUnpack
      dpkg-deb -x "$src" .
      runHook postUnpack
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/bin"
      cp -a opt "$out/"
      cp -a usr/share "$out/"
      substituteInPlace "$out/share/applications/mydouyin.desktop" \
        --replace-fail 'Exec=/opt/mydouyin/mydouyin' "Exec=$out/bin/mydouyin"
      runHook postInstall
    '';

    postFixup = ''
      makeWrapper "$out/opt/mydouyin/mydouyin" "$out/bin/mydouyin" \
        "''${gappsWrapperArgs[@]}" \
        --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
        --prefix PATH : ${lib.makeBinPath [pkgs.xdg-utils pkgs.gst_all_1.gstreamer]}
    '';

    installCheckPhase = ''
      runHook preInstallCheck
      export HOME="$TMPDIR/home"
      mkdir -p "$HOME"
      desktop-file-validate "$out/share/applications/mydouyin.desktop"
      actualVersion=$("$out/bin/mydouyin" --version)
      echo "$actualVersion"
      test "$actualVersion" = "MyDouyin v${version} (linux/amd64)"
      runHook postInstallCheck
    '';

    passthru.updateScript = pkgs.callPackage ../../lib/update-script.nix {
      script = "update-mydouyin.sh";
    };

    meta = {
      description = "Native desktop client for Douyin, Hongguo and other video platforms";
      homepage = "https://github.com/margbug01/MyDouyin";
      changelog = "https://github.com/margbug01/MyDouyin/releases/tag/v${version}";
      license = lib.licenses.asl20;
      mainProgram = "mydouyin";
      platforms = ["x86_64-linux"];
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
