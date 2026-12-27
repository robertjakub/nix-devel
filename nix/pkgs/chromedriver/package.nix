{ lib
, stdenv
, fetchzip
, autoPatchelfHook
, dbus
, glib
, libxcb
, nspr
, nss
,
}:

# chromedriver, the WebDriver implementation that drives Chrome. It must
# match the browser version exactly, so `version` mirrors
# ../chrome-for-testing/package.nix -- bump both together. The per-platform
# hashes are the recursive hashes of the unpacked chromedriver zips
# (`nix-prefetch-url --unpack` + `nix hash convert --to sri`, same as the
# browser's); `pkgs-update` checks the browser version only and this one
# follows it.
let
  version = "159.0.8154.112";

  # One entry per host system: the platform name Google uses in the URL and
  # the hash of the unpacked zip contents.
  perSystem = {
    x86_64-linux = {
      platform = "linux64";
      hash = "sha256-f12N+HonB3BXW5XAJaGHNlqxGTM5cnsDYqmoBIPlacs=";
    };
    aarch64-linux = {
      platform = "linux-arm64";
      hash = "sha256-UUtaLlfOXbK9wwbFlNCijzY+5nv66gU1SLJvHKRSl60=";
    };
    x86_64-darwin = {
      platform = "mac-x64";
      hash = "sha256-eb3u3FIGyH/NrL3UPWBSn66Yb7aFBBZqGwx9SjkdcOQ=";
    };
    aarch64-darwin = {
      platform = "mac-arm64";
      hash = "sha256-jne0fLXOs3LCWDZlQ4Vl5K4FTr8GOQX2pWZ3jjihGhc=";
    };
  };

  cfg =
    perSystem.${stdenv.hostPlatform.system}
      or (throw "chromedriver has no upstream build for ${stdenv.hostPlatform.system}");

  # Shared libraries the Linux `chromedriver` links against
  # (`patchelf --print-needed`), mapped to their nixpkgs providers.
  linuxLibraries = [
    dbus
    glib
    libxcb
    nspr
    nss
  ];
in
stdenv.mkDerivation (finalAttrs: {
  pname = "chromedriver";
  inherit version;

  src = fetchzip {
    url = "https://storage.googleapis.com/chrome-for-testing-public/${version}/${cfg.platform}/chromedriver-${cfg.platform}.zip";
    hash = cfg.hash;
  };

  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux linuxLibraries;

  installPhase = ''
    runHook preInstall

    mkdir -p $out/bin $out/share/chromedriver
    cp ${finalAttrs.src}/chromedriver $out/bin/chromedriver
    cp ${finalAttrs.src}/LICENSE.chromedriver ${finalAttrs.src}/THIRD_PARTY_NOTICES.chromedriver \
      $out/share/chromedriver/

    runHook postInstall
  '';

  meta = {
    description = "WebDriver implementation for Chrome, version-matched to chrome-for-testing";
    homepage = "https://developer.chrome.com/blog/chrome-for-testing";
    license = lib.licenses.bsd3;
    platforms = builtins.attrNames perSystem;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "chromedriver";
    maintainers = with lib.maintainers; [ robertjakub ];
  };
})
