{
  lib,
  stdenv,
  fetchFromGitHub,
}:

# apfel builds with the host Swift toolchain and the macOS 27 SDK (FoundationModels).
# Neither is available inside the Nix sandbox, so this package is darwin-only and
# relies on the system Xcode / Command Line Tools (__noChroot).
let
  version = "1.20.0";

  # Use the host Command Line Tools toolchain and SDK. The darwin stdenv exports
  # its own SDKROOT / NIX_* compiler flags, which break the SwiftPM manifest build.
  swiftEnv = ''
    unset SDKROOT MACOSX_DEPLOYMENT_TARGET NIX_CFLAGS_COMPILE NIX_LDFLAGS DEVELOPER_DIR
    export DEVELOPER_DIR=/Library/Developer/CommandLineTools
    export SDKROOT="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)"
    export PATH=/Library/Developer/CommandLineTools/usr/bin:/usr/bin:/bin:$PATH
  '';

  src = fetchFromGitHub {
    owner = "Arthur-Ficial";
    repo = "apfel";
    tag = "v${version}";
    hash = "sha256-qi69Hjw0Ky4YIeFfSKimWG/RkYdCoXQyGSjrTBsKno8=";
  };

  # SwiftPM dependencies, resolved from Package.resolved. The fixed-output hash
  # pins the fetched checkouts; replace lib.fakeHash with the value reported by
  # the first build.
  deps = stdenv.mkDerivation {
    pname = "apfel-swift-deps";
    inherit version src;

    __noChroot = true;

    buildPhase = ''
      runHook preBuild
      export HOME=$TMPDIR
      ${swiftEnv}
      swift package \
        --disable-sandbox \
        --scratch-path "$TMPDIR/.build" \
        --cache-path "$TMPDIR/cache" \
        --config-path "$TMPDIR/config" \
        --security-path "$TMPDIR/security" \
        resolve
      runHook postBuild
    '';

    # Fixup would rewrite shebangs in .git/hooks samples and trips on the
    # macOS stat(1) flags, and the checkouts do not need git metadata anyway.
    dontFixup = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      find "$TMPDIR/.build/checkouts" -name .git -prune -exec rm -rf {} +
      cp -r "$TMPDIR/.build/checkouts" $out/checkouts
      cp "$TMPDIR/.build/workspace-state.json" $out/workspace-state.json
      runHook postInstall
    '';

    outputHashAlgo = "sha256";
    outputHashMode = "recursive";
    outputHash = "sha256-A515G61McwgrYeUgJBtPeghDR0zB0Hi+BpWQbBderCA=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "apfel";
  inherit version src;

  __noChroot = true;

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    export HOME=$TMPDIR
    ${swiftEnv}
    mkdir -p .build
    cp -r ${deps}/checkouts .build/checkouts
    cp ${deps}/workspace-state.json .build/workspace-state.json
    chmod -R u+w .build

    swift build \
      -c release \
      --build-system native \
      --disable-sandbox \
      --disable-automatic-resolution \
      --skip-update \
      --scratch-path .build

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    # BSD install -D fails to create its temp file on this host, so make the
    # directories explicitly and copy.
    mkdir -p $out/bin
    cp .build/release/apfel $out/bin/apfel
    chmod 755 $out/bin/apfel

    mkdir -p $out/share/man/man1
    for f in man/*.1; do
      [ -e "$f" ] && cp "$f" $out/share/man/man1/
    done

    runHook postInstall
  '';

  doCheck = false;

  # Fixup (strip, man gzip, shebang patching) relies on GNU find/cut, which the
  # macOS build host does not provide; a Swift binary needs none of it.
  dontFixup = true;

  meta = {
    description = "The free AI already on your Mac: on-device Apple Intelligence as a CLI, OpenAI-compatible server and chat";
    homepage = "https://github.com/Arthur-Ficial/apfel";
    changelog = "https://github.com/Arthur-Ficial/apfel/releases/tag/v${version}";
    license = lib.licenses.mit;
    platforms = [ "aarch64-darwin" ];
    mainProgram = "apfel";
  };
})
