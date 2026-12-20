{
  lib,
  pkgs,
}: let
  pname = "workbuddy";
  version = "5.11.8.45417984";

  runtimeLibs = with pkgs; [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    cairo
    cups
    dbus
    expat
    glib
    gtk3
    libappindicator-gtk3
    libdrm
    libGL
    libgbm
    libnotify
    libsecret
    libuuid
    libx11
    libxcb
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxkbcommon
    libxrandr
    libxscrnsaver
    libxtst
    nspr
    nss
    pango
    stdenv.cc.cc.lib
    udev
    zlib
  ];
in
  pkgs.stdenvNoCC.mkDerivation {
    inherit pname version;

    src = pkgs.fetchurl {
      url = "https://download.codebuddy.cn/workbuddy/saas/linux-x64-deb/WorkBuddy-linux-x64-deb-5.11.8.45417984-2cb2a2cb.deb";
      hash = "sha256-kW0ajgjzOwtjdtb+mdMP4+FbpoCgP36+UCN+6NdXaiI=";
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
      ++ (with pkgs; [adwaita-icon-theme gsettings-desktop-schemas]);
    runtimeDependencies = with pkgs; [libappindicator-gtk3 libGL libnotify libsecret libuuid];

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

      mkdir -p "$out/bin" "$out/opt"
      cp -a opt/WorkBuddy "$out/opt/"
      cp -a usr/share "$out/"

      # These optional modules target other architectures or C libraries.
      rm -rf "$out/opt/WorkBuddy/resources/app.asar.unpacked/node_modules/koffi/build/koffi/musl_x64" \
        "$out/opt/WorkBuddy/resources/app.asar.unpacked/node_modules/@lydell/node-pty-linux-arm64"

      substituteInPlace "$out/share/applications/workbuddy.desktop" \
        --replace-fail 'Exec=/opt/WorkBuddy/workbuddy' "Exec=$out/bin/workbuddy"

      # Normalize the bundled Python shim's relative DT_NEEDED before autoPatchelf.
      patchelf --replace-needed '$ORIGIN/../lib/libpython3.13.so.1.0' libpython3.13.so.1.0 \
        "$out/opt/WorkBuddy/resources/runtime/python/lib/libpython3.so"

      runHook postInstall
    '';

    postFixup = ''
      makeWrapper "$out/opt/WorkBuddy/workbuddy" "$out/bin/workbuddy" \
        "''${gappsWrapperArgs[@]}" \
        --unset ELECTRON_RUN_AS_NODE \
        --prefix PATH : "$out/opt/WorkBuddy/resources/runtime/node/bin:$out/opt/WorkBuddy/resources/runtime/python/bin:${lib.makeBinPath [pkgs.xdg-utils]}" \
        --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibs}" \
        --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-wayland-ime --wayland-text-input-version=3}}"
    '';

    installCheckPhase = ''
      runHook preInstallCheck
      desktop-file-validate "$out/share/applications/workbuddy.desktop"
      ELECTRON_RUN_AS_NODE=1 "$out/opt/WorkBuddy/workbuddy" \
        -e 'require("node:assert").ok(process.versions.electron)'
      "$out/opt/WorkBuddy/resources/runtime/node/bin/node" --version
      "$out/opt/WorkBuddy/resources/runtime/python/bin/python3" \
        -c 'import ctypes, sqlite3, ssl, tkinter'
      "$out/opt/WorkBuddy/resources/app.asar.unpacked/cli/vendor/ripgrep/x64-linux/rg" --version
      runHook postInstallCheck
    '';

    passthru.updateScript = pkgs.callPackage ../../lib/update-script.nix {
      script = "update-workbuddy.sh";
    };

    meta = {
      description = "Tencent WorkBuddy AI agent desktop application";
      homepage = "https://www.workbuddy.cn";
      license = lib.licenses.unfree;
      mainProgram = "workbuddy";
      platforms = ["x86_64-linux"];
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
