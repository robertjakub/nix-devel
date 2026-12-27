{ lib
, stdenv
, makeWrapper
, chrome-for-testing
, experimentalBrowser ? null
,
}:
let
  # The backend is Google's prebuilt Chrome for Testing binary (see
  # ../chrome-for-testing) on every platform. This replaces the old backends
  # -- nixpkgs chromium on Linux (a full Chromium source build) and
  # google-chrome on Darwin -- with a single upstream artifact. Like Chrome
  # for Testing, this package is unfree: building it needs
  # NIXPKGS_ALLOW_UNFREE=1.
  #
  # Sandbox: the store's chrome_sandbox cannot become setuid, so Chrome
  # falls back to the kernel's user-namespace sandbox. Where that is not
  # available (some NixOS or container setups) pass --no-sandbox through the
  # wrapper's "$@"; it is deliberately not a default here, because the
  # renderer sandbox is what protects the host from untrusted pages.
  # Backend selection: by default the Chrome for Testing prebuilt above
  # (unfree). Passing `experimentalBrowser` -- any derivation providing
  # bin/chromium, in practice the source-built experiments/chromium-darwin
  # port -- switches to that instead: free (bsd3), no NIXPKGS_ALLOW_UNFREE
  # needed, and on darwin not a Google prebuilt.
  experimental = experimentalBrowser != null;

  browser =
    if experimental
    then experimentalBrowser
    else chrome-for-testing;

  browserExe =
    if experimental
    then "${experimentalBrowser}/bin/chromium"
    else lib.getExe chrome-for-testing;
in
stdenv.mkDerivation (finalAttrs: {
  pname = "chromium-headless";
  version = browser.version;

  nativeBuildInputs = [ makeWrapper ];

  buildCommand = ''
    runHook preInstall

    mkdir -p $out/bin
    makeWrapper ${browserExe} $out/bin/chromium-headless \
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
    description =
      "Chromium in headless mode ("
      + (if experimental then "experimental chromium-darwin backend" else "Chrome for Testing backend")
      + ")";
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
