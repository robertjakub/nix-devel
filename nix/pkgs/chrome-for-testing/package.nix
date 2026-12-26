{ lib
, stdenv
, fetchzip
, makeWrapper
, autoPatchelfHook
, alsa-lib
, at-spi2-core
, cairo
, cups
, dbus
, expat
, glib
, libX11
, libXcomposite
, libXdamage
, libXext
, libXfixes
, libXrandr
, libgbm
, libxcb
, libxkbcommon
, nspr
, nss
, pango
, systemdLibs
,
}:

# Google publishes prebuilt "Chrome for Testing" binaries per platform for
# browser-automation testing:
#   https://developer.chrome.com/blog/chrome-for-testing
# The zips follow a fixed URL pattern, and each unpacks into a single
# chrome-<platform>/ directory, which fetchzip strips:
#   https://storage.googleapis.com/chrome-for-testing-public/<version>/<platform>/chrome-<platform>.zip
#
# Fetching the official binaries avoids the huge Chromium source build (the
# nixpkgs `chromium` package, Linux-only) and gives Linux and macOS the same
# upstream artifact.
#
# Bumping: update `version`, then refresh each platform hash with:
#   nix-prefetch-url --unpack <url>    # recursive hash of the *unpacked* tree
#   nix hash convert --hash-algo sha256 --to sri <hash>
# (fetchzip hashes the unpacked contents, not the zip itself.)
let
  version = "159.0.8154.112";

  # One entry per host system: the platform name Google uses in the URL, the
  # hash of the unpacked zip contents, and the executable path inside it.
  perSystem = {
    x86_64-linux = {
      platform = "linux64";
      hash = "sha256-PJVL2a0VXevwT793lI1gZSLPnA9/Q5AR7FQkR8BQ5DU=";
      exec = "chrome";
    };
    aarch64-linux = {
      platform = "linux-arm64";
      hash = "sha256-zXdrKtxjjEHIiSRM4e7LIsXqHOZSl1teaPVGRD+6Aw8=";
      exec = "chrome";
    };
    x86_64-darwin = {
      platform = "mac-x64";
      hash = "sha256-HsgOKu1+DwxTIrTloIgcpIvCY+suYVAHWiQS9ozmK6Y=";
      exec = "Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing";
    };
    aarch64-darwin = {
      platform = "mac-arm64";
      hash = "sha256-mowJyFWdrJcl6BMYeaL0p46BqEGblQ4KuybnTL2Ec9Q=";
      exec = "Google Chrome for Testing.app/Contents/MacOS/Google Chrome for Testing";
    };
  };

  cfg =
    perSystem.${stdenv.hostPlatform.system}
      or (throw "chrome-for-testing has no upstream build for ${stdenv.hostPlatform.system}");

  # Shared libraries the Linux `chrome` binary links against (verified with
  # `patchelf --print-needed`), mapped to their nixpkgs providers. The bundled
  # libEGL/libGLESv2/swiftshader are dlopen'd, not linked, and need no deps.
  linuxLibraries = [
    alsa-lib
    at-spi2-core # provides libatk, libatk-bridge and libatspi
    cairo
    cups
    dbus
    expat
    glib
    libX11
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libXrandr
    libgbm
    libxcb
    libxkbcommon
    nspr
    nss
    pango
    systemdLibs # libudev
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "chrome-for-testing";
  inherit version;

  src = fetchzip {
    url = "https://storage.googleapis.com/chrome-for-testing-public/${version}/${cfg.platform}/chrome-${cfg.platform}.zip";
    hash = cfg.hash;
  };

  nativeBuildInputs = [ makeWrapper ] ++ lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux linuxLibraries;

  installPhase = ''
    runHook preInstall

    # Keep the whole unpacked tree: Chrome locates its resources relative to
    # the executable, and the macOS zip carries a full .app bundle (frameworks,
    # helpers, symlinks) that must stay intact. cp -R keeps symlinks as-is on
    # both GNU and BSD.
    mkdir -p $out/opt
    cp -R ${finalAttrs.src} $out/opt/chrome-for-testing

    mkdir -p $out/bin
    makeWrapper "$out/opt/chrome-for-testing/${cfg.exec}" $out/bin/chrome-for-testing

    runHook postInstall
  '';

  meta = {
    description = "Google Chrome for Testing: the prebuilt browser binary for browser automation";
    homepage = "https://developer.chrome.com/blog/chrome-for-testing";
    license = lib.licenses.unfree;
    platforms = builtins.attrNames perSystem;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "chrome-for-testing";
    maintainers = with lib.maintainers; [ robertjakub ];
  };
})
