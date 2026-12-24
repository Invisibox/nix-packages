# Adapted from ccicnce113424/nix-packages. See LICENSE.ccicnce113424.
{
  lib,
  stdenv,
  rustPlatform,
  rust,
  fetchFromGitHub,
  bpf-linker,
  llvmPackages_23,
  cmake,
  gitMinimal,
  iproute2,
  makeWrapper,
  ninja,
  symlinkJoin,
  versionCheckHook,
  aws-lc,
  pkg-config,
  sqlite,
  rust-jemalloc-sys,
  callPackage,
}: let
  rustPrebuilt = rust.packages.prebuilt;
  sysroot = symlinkJoin {
    name = "rustc-bootstrap-with-libsrc";
    paths = [rustPrebuilt.rustc-unwrapped];
    postBuild = ''
      mkdir -p "$out/lib/rustlib/src/rust"
      ln -s ${rustPlatform.rustLibSrc} "$out/lib/rustlib/src/rust/library"
    '';
  };
  rustcWithLibSrc = rustPrebuilt.rustc.override {inherit sysroot;};
  bpfLinker = bpf-linker.override {llvmPackagesForLinker = llvmPackages_23;};
  # The bundle receipt hashes this script, so both builds must use the same patch.
  ebpfPatch = ./ebpf-nix-toolchain.patch;
in
  rustPlatform.buildRustPackage (finalAttrs: {
    pname = "honk-core";
    version = "0.1.0-beta.8";

    src = fetchFromGitHub {
      owner = "daeuniverse";
      repo = "honk";
      tag = "v${finalAttrs.version}";
      hash = "sha256-JEaJnjV4dro6gBapDr7Nq71KUaIDQ3zDpdTO5LvB6t4=";
    };

    patches = [ebpfPatch ./gro-receiver-default.patch];

    # The eBPF crate has its own Cargo.lock and builds outside the workspace.
    honk-ebpf = stdenv.mkDerivation (ebpfAttrs: {
      pname = "honk-ebpf";
      inherit (finalAttrs) version src;
      patches = [ebpfPatch];

      __structuredAttrs = true;
      strictDeps = true;
      dontStrip = true;
      dontPatchELF = true;
      noAuditTmpdir = true;

      cargoRoot = "crates/honk-ebpf";
      cargoDeps = rustPlatform.fetchCargoVendor {
        inherit (ebpfAttrs) pname version src cargoRoot;
        hash = "sha256-1LXe/083TMQlmdyS8gIKzrCdbHEolvGOdI6EWSOwVhY=";
      };

      nativeBuildInputs = [rustPlatform.cargoSetupHook bpfLinker llvmPackages_23.llvm rustcWithLibSrc rustPrebuilt.cargo];
      env.RUSTC_BOOTSTRAP = "1";

      postPatch = ''
        cp -a ${rustPlatform.rustVendorSrc}/. "$cargoDepsCopy/source-registry-0/"
      '';

      buildPhase = ''
        runHook preBuild
        # Builds, stamps and verifies all objects required by the legacy-tc feature.
        sh ci/ebpf-objects.sh build legacy-tc
        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall
        install -Dm444 -t "$out" crates/honk-ebpf/target/bpfel-unknown-none/release/prebuilt/*
        runHook postInstall
      '';
    });

    cargoHash = "sha256-LFdWmwWBvBlq3RrqCp/R4qTNNVhezofB0cGT3cudzwA=";

    __structuredAttrs = true;
    strictDeps = true;
    stripAllList = ["bin"];

    # Honk serves the separately packaged UI through native_api.ui.
    buildFeatures = ["honk-core/ebpf" "honk-core/native-api"];
    cargoBuildFlags = ["--package" "honk-core" "--package" "honk-tool"];

    nativeBuildInputs = [cmake gitMinimal makeWrapper ninja pkg-config rustPlatform.bindgenHook];
    buildInputs = [aws-lc sqlite rust-jemalloc-sys];

    # Ninja is used by boring-sys. Cargo still owns the outer build phases.
    dontUseNinjaBuild = true;
    dontUseNinjaCheck = true;
    dontUseNinjaInstall = true;
    env.CMAKE_GENERATOR = "Ninja";
    env.GITHUB_REF = "refs/tags/v${finalAttrs.version}";
    env.HONK_EBPF_PREBUILT_DIR = "${finalAttrs.honk-ebpf}";

    postInstall = ''
      unit="$out/lib/systemd/system/honk-core.service"
      install -Dm644 install/honk-core.service "$unit"
      substituteInPlace "$unit" --replace-fail /usr/bin/honk-core "$out/bin/honk-core"
    '';

    postFixup = ''
      wrapProgram "$out/bin/honk-tool" --prefix PATH : ${lib.makeBinPath [iproute2]}
    '';

    # Upstream integration tests need eBPF, namespaces and live endpoints.
    doCheck = false;
    doInstallCheck = true;
    nativeInstallCheckInputs = [versionCheckHook];

    passthru = {
      inherit (finalAttrs) honk-ebpf;
      updateScript = callPackage ../../lib/update-script.nix {
        script = "update-honk-core.sh";
      };
    };

    meta = {
      description = "Linux transparent proxy with native and Clash APIs";
      homepage = "https://github.com/daeuniverse/honk";
      changelog = "https://github.com/daeuniverse/honk/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.gpl3Only;
      mainProgram = "honk-core";
      platforms = lib.platforms.linux;
    };
  })
