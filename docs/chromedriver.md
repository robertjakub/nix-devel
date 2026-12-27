# chromedriver

chromedriver is the WebDriver implementation that drives Chrome. It is
version-matched to the [chrome-for-testing](chrome-for-testing.md) browser:
the two packages pin the same upstream version and must be bumped together.
Like the browser, it is fetched as a prebuilt zip from Google's Chrome for
Testing bucket (`linux64`, `linux-arm64`, `mac-x64`, `mac-arm64`) rather than
built from source.

## Build

```sh
nix build .#chromedriver
./result/bin/chromedriver --version
```

## Use

Run the driver and point any WebDriver client (Selenium, Puppeteer,
Playwright, WebDriverIO) at it:

```sh
./result/bin/chromedriver --port=9515
```

The driver needs a browser binary of the same version; give it one with
`--browser-path` (or the client's `binary`/`chrome-binary` capability), e.g.
the `chrome-for-testing` package's `$out/opt/chrome-for-testing/chrome`.

## Use in a derivation

```nix
{
  environment.systemPackages = [ inputs.nix-devel.packages.${pkgs.system}.chromedriver ];
}
```

or, with the overlay:

```nix
{
  nixpkgs.overlays = [ inputs.nix-devel.overlays.default ];
  environment.systemPackages = [ pkgs.dev.chromedriver ];
}
```

## Experimental backend

`chromedriver-experimental` (Darwin only; see
[chromium-darwin](chromium-darwin.md)) is built from the same source tree as
the experimental Chromium port, so driver and browser are version-matched by
construction. Unlike the CfT driver above, its wrapper has `--browser-path`
baked in, pointing at the paired `Chromium.app` — WebDriver clients need no
binary capability:

```sh
nix build .#chromedriver-experimental   # needs chromium-darwin built first
./result/bin/chromedriver --port=9515
```

## Packaging notes

- Same URL pattern and `fetchzip` recursiveHash semantics as
  [chrome-for-testing](chrome-for-testing.md); the hashes cover the unpacked
  tree (`chromedriver` plus the two license files).
- Linux: `autoPatchelfHook` against the small `DT_NEEDED` set (glib, nspr,
  nss, dbus, libxcb); Darwin: the binary installs unmodified.
- The zip's license files (`LICENSE.chromedriver`, BSD-3-Clause, and
  `THIRD_PARTY_NOTICES.chromedriver`) install under
  `$out/share/chromedriver`.
- Bumping: set `version` in both this package and
  `nix/pkgs/chrome-for-testing/package.nix`, then refresh the four hashes
  here the same way (the commands are in the comment at the top of each
  file). `pkgs-update` reports the browser version only; chromedriver
  follows it.

## Source

Fetched from Google's Chrome for Testing public bucket at the version pinned
in `nix/pkgs/chromedriver/package.nix`, in lockstep with chrome-for-testing.
