# chromium-darwin (experimental Chromium backend)

The experimental, source-built **Chromium for aarch64-darwin (Apple Silicon
macOS)** backend, as an alternative to the prebuilt
[chrome-for-testing](chrome-for-testing.md) artifacts. It is a fork of
nixpkgs' Linux-only `chromium` package living under
[`experiments/chromium-darwin`](../experiments/chromium-darwin) — see its
[README](../experiments/chromium-darwin/README.md) for porting details and the
[`nixpkgs diff`](../experiments/chromium-darwin-nixpkgs.diff) for the exact
delta against the pinned nixpkgs.

## Packages (Darwin only)

| Package | Provides |
|---|---|
| `chromium-darwin` | full wrapper: `bin/chromium` + `bin/chromedriver` (with `--browser-path` baked in) |
| `chromium-headless-experimental` | `bin/chromium-headless` — `chromium-darwin` plus `--headless --no-first-run --no-default-browser-check` |
| `chromedriver-experimental` | `bin/chromedriver` — same source build as the browser, so version-matched by construction |

## CfT vs. experimental backend

| | `chromium-headless` / `chromedriver` (CfT) | `*-experimental` (this) |
|---|---|---|
| Source | Google prebuilt zips (Chrome for Testing) | source build from the fork |
| License | unfree (`NIXPKGS_ALLOW_UNFREE=1`) | **bsd3 — no unfree needed** |
| Platforms | linux64, linux-arm64, mac-x64, mac-arm64 | aarch64-darwin only |
| Version | 159.0.8154.112 | 159.0.8154.58 (tracks the nixpkgs pin) |
| Build cost | download only | ~2–4.5 h on 18 cores, tens of GB |
| Hermetic | yes | **no** — host Xcode + flags below |
| chromedriver pairing | manual (`--browser-path` / client capability) | automatic (baked into the wrapper) |

## Building

Pure flake build, using the configured `sandbox = relaxed` (the nix-darwin
default) -- no `--impure` and no option overrides:

```sh
nix build .#chromium-darwin --keep-failed --print-build-logs
```

Why this works: the `chromium-unwrapped` derivation sets `__noChroot = true`
(darwin-gated in `experiments/chromium-darwin/common.nix`), so under
`sandbox = relaxed` **only that derivation** runs unsandboxed and can reach
the host Xcode/SDK; all other derivations -- including the wrapper and the
`apple-devtools-shims` package -- stay sandboxed. Strict `sandbox = true`
rejects `__noChroot` derivations outright, so don't use it. The old
`--option sandbox false --option build-users-group ""` overrides are no
longer needed: the nix daemon + `nixbld` build users are what make
sandboxing possible in the first place.

Once `chromium-darwin` is in the store, the two wrapper packages are hermetic
and build without flags:

```sh
nix build .#chromium-headless-experimental .#chromedriver-experimental
```

## Use

```sh
# headless render
./result-chromium-darwin/bin/chromium --headless --dump-dom 'data:text/html,<h1>ok</h1>'

# WebDriver — no binary capability needed (--browser-path is baked in)
./result/bin/chromedriver --port=9515
```

Notes:

- Pair drivers with browsers **within the same backend** — the CfT driver and
  the experimental browser are different builds; don't mix.
- The experimental browser is smoke-tested headless; GUI mode is untested.
- Bumping: the fork tracks the nixpkgs chromium snapshot at copy time;
  rebasing means re-applying the diff (it is the porting map).
