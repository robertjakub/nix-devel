# chrome-for-testing

Chrome for Testing is the prebuilt browser binary Google publishes per
platform for browser-automation testing. This flake fetches the official
zips instead of building Chromium from source — the nixpkgs `chromium`
package is Linux-only and takes hours to compile — and exposes two packages
on top of them:

- `chrome-for-testing`: the raw browser, with the executable wrapped into
  `$out/bin/chrome-for-testing`.
- `chromium-headless`: the same browser launched in headless mode
  (`--headless --no-first-run --no-default-browser-check`; further flags
  pass through).

Both are available on `x86_64-linux`, `aarch64-linux`, `x86_64-darwin` and
`aarch64-darwin`. Neither has a NixOS module or a nix-darwin module; they
are plain packages.

The license is unfree (the Chrome terms): building them needs
`NIXPKGS_ALLOW_UNFREE=1`.

## Build

```sh
NIXPKGS_ALLOW_UNFREE=1 nix build .#chrome-for-testing
NIXPKGS_ALLOW_UNFREE=1 nix build .#chromium-headless
./result/bin/chrome-for-testing --version
./result/bin/chromium-headless --dump-dom https://example.com/
```

## Use

```sh
chromium-headless --screenshot=page.png --window-size=1024,768 https://example.com/
chromium-headless --dump-dom https://example.com/ > page.html
```

## Use in a derivation

```nix
{
  environment.systemPackages = [ inputs.nix-devel.packages.${pkgs.system}.chromium-headless ];
}
```

or, with the overlay:

```nix
{
  nixpkgs.overlays = [ inputs.nix-devel.overlays.default ];
  environment.systemPackages = [ pkgs.dev.chromium-headless ];
}
```

## Packaging notes

- The zips follow a fixed upstream URL pattern,
  `https://storage.googleapis.com/chrome-for-testing-public/<version>/<platform>/chrome-<platform>.zip`,
  and each unpacks into a single `chrome-<platform>/` directory, which
  `fetchzip` strips. Its `recursiveHash` means the pinned hashes cover the
  *unpacked* tree, not the zip itself.
- Linux: the binary is patched with `autoPatchelfHook` against the exact set
  of shared libraries it links (`DT_NEEDED`: glib, nspr, nss, at-spi2-core,
  dbus, cups, expat, libxcb, libxkbcommon, alsa-lib, libgbm, the X11 libs,
  cairo, pango, libudev). The bundled `libEGL`, `libGLESv2` and swiftshader
  are dlopen'd and get patched along with the rest.
- Darwin: the `.app` bundle is kept intact (its framework symlinks matter)
  and the inner executable is wrapped; Google's code signature stays valid.
- `chrome_sandbox` cannot become setuid from the read-only store, so a
  sandboxed Chrome on a NixOS host may refuse to start; pass `--no-sandbox`
  through the wrapper when that happens.
- Bumping is manual (`pkgs-update` only checks): set `version`, then refresh
  each platform hash with `nix-prefetch-url --unpack <url>` followed by
  `nix hash convert --hash-algo sha256 --to sri <hash>`. The procedure is
  repeated in the comment at the top of `nix/pkgs/chrome-for-testing/package.nix`.

## Source

Fetched from Google's Chrome for Testing public bucket at the version pinned
in `nix/pkgs/chrome-for-testing/package.nix`. The current stable version is
published at
`https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions.json`,
which is what `nix run .#pkgs-update -- --check chrome-for-testing` compares
against.
