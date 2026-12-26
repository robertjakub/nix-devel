{ lib
, stdenv
, makeWrapper
, chrome-for-testing
,
}:
let
  # The backend is Google's prebuilt Chrome for Testing binary (see
  # ../chrome-for-testing) on every platform. This replaces the old backends
  # -- nixpkgs chromium on Linux (a full Chromium source build) and
  # google-chrome on Darwin -- with a single upstream artifact. Like Chrome
  # for Testing, this package is unfree: building it needs
  # NIXPKGS_ALLOW_UNFREE=1.
  browser = chrome-for-testing;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "chromium-headless";
  version = browser.version;

  nativeBuildInputs = [ makeWrapper ];

  buildCommand = ''
    runHook preInstall

    mkdir -p $out/bin
    makeWrapper ${lib.getExe browser} $out/bin/chromium-headless \
      --add-flags "--headless" \
      --add-flags "--no-first-run" \
      --add-flags "--no-default-browser-check"

    runHook postInstall
  '';

  passthru = {
    # The browser this wrapper was built against, e.g. for version checks.
    inherit browser;
  };

  meta = {
    description = "Chromium in headless mode (Chrome for Testing backend)";
    homepage =
      browser.meta.homepage
        or "https://www.chromium.org/Home";
    changelog = browser.meta.changelog or null;
    license = browser.meta.license;
    platforms = browser.meta.platforms;
    mainProgram = "chromium-headless";
    maintainers = with lib.maintainers; [ robertjakub ];
  };
})
