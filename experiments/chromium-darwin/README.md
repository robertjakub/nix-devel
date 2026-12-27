# chromium-darwin — Chromium 159 for aarch64-darwin (macOS)

Fork of nixpkgs-unstable's `pkgs/applications/networking/browsers/chromium`
(this repo's `flake.lock` pin) ported so Chromium **builds and runs on Apple
Silicon macOS**. Upstream chromium is Linux-only (meta.platforms, unbundle
toolchain, setuid sandbox, ELF install layout); this fork gates the Linux
assumptions, adds the Darwin toolchain/bundle handling, and produces a working
`bin/chromium`.

**Status: ✅ working** (2026-12-27, chromium 159.0.8154.58):

```console
$ ./result-chromium-darwin/bin/chromium --headless --dump-dom 'data:text/html,<h1>ok</h1>'
<html><head></head><body><h1>ok</h1></body></html>   # rc=0
```

## Build

Non-hermetic by design: GN's SDK detection and the Apple tools need the **host
Xcode** (`/Applications/Xcode.app` + CLT). `xcode-select` may point anywhere —
the in-tree shims rewrite `DEVELOPER_DIR` per tool.

The chromium derivation sets `__noChroot = true` (darwin-gated in
`common.nix`), so with `sandbox = relaxed` **only that derivation** runs
unsandboxed; every other derivation (wrapper, shims, dependencies) stays
sandboxed. Strict `sandbox = true` rejects `__noChroot` derivations, so keep
`sandbox = relaxed` (the nix-darwin default). Build purely through the flake --
no `--impure`, no option overrides:

```sh
nix build .#chromium-darwin \
  --keep-failed --print-build-logs \
  -o result-chromium-darwin
```

(Add `--option sandbox relaxed` explicitly if your local `nix.conf` differs.)
The result is the **wrapper** (yields `bin/chromium` + `bin/chromedriver`); the
unwrapped browser derivation is its input. Full build: ~2–4.5 h on 18 cores
(observed 1h55m–4h33m depending on machine state), tens of GB of `out/Release`
scratch. Builds run as the daemon's `nixbld` users, so `--keep-failed` dirs are
owned by those users.

## Diff vs pinned nixpkgs

Full diff: [`../chromium-darwin-nixpkgs.diff`](../chromium-darwin-nixpkgs.diff)
— 7 files, +384/−88 (labels `a/upstream` = nixpkgs package dir, `b/fork` =
this dir; the vendored binary appears as a marker only). Regenerate:

```sh
NP=$(nix eval --raw --impure --expr \
  'builtins.fetchTree (builtins.fromJSON (builtins.readFile ./flake.lock)).nodes.nixpkgs.locked')
git diff --no-index "$NP/pkgs/applications/networking/browsers/chromium" \
  experiments/chromium-darwin
```

Changed: `common.nix`, `browser.nix`, `default.nix`; added: three
`chromium-darwin-*.patch` files + vendored `files/angle-metal/gpu_shader_cache.bin`.

## Port highlights

- **Gating** — ~24 Linux-only deps, gn flags, and phase hooks behind
  `stdenv.hostPlatform.isLinux` (v4l2, pulseaudio, pipewire, alsa/snd, glibc
  gconv, setuid `chrome_sandbox`, patchelf/vulkan postFixup, gtk/XDG wrapper
  deps, `use_system_libffi`, …); the Linux unbundle toolchains are selected
  only on Linux/cross, mac uses `//build/toolchain/mac:clang_arm64`.
- **appleDevTools shim** (`common.nix`, runCommand) — `xcodebuild`/`xcrun`/
  `xcode-select`/`sw_vers`/`codesign`/`mig` wrappers that replace stdenv's
  poisoned apple-sdk `DEVELOPER_DIR` with the real Xcode when Apple tools are
  invoked; prepended to `PATH` in `preConfigure`/`preBuild`.
- **macOS SDK policy** — `mac_deployment_target`/`mac_min_system_version =
  "14.0"` (nixpkgs rustc emits 14.0 objects).
- **Platform binary paths** — node → `mac_arm64/`, typescript → `mac-arm64/`,
  `dsymutil` → LLVM's, ANGLE Metal `gpu_shader_cache.bin` vendored from CIPD
  resource `chromium/gpu/angle-metal-shader-libraries` (instance
  `S0FPOVKrgaiqyuR20SSHiPorLgYez29bfwEdKBobUMMC`).
- **crubit rpath fix** — postFixup adds an rpath to the rustc lib dir for
  `cc_bindings_from_rs` (macOS Rust binaries carry no `LC_RPATH` → dyld abort).
- **installPhase (darwin branch)** — mac has no flat `out/Release/locales` or
  bare `chrome` binary; locales ship as `.lproj` dirs inside
  `Chromium Framework.framework`. Install copies `resources/`,
  `chrome_crashpad_handler` (exists at top level on mac), and the assembled
  **`Chromium.app`** bundle (`cp -R`, keeping framework symlinks).
  `mkdir -p "$sandbox/bin"` is unconditional: nix requires every declared
  output to exist, and mac never builds `chrome_sandbox`.
- **Wrapper (`default.nix`)** — darwin `browserBinary` =
  `libexec/chromium/Chromium.app/Contents/MacOS/Chromium` (exec'ing the real
  path keeps `@executable_path/../Frameworks/…` resolvable inside the bundle);
  Linux-only gtk3/gtk4/glib/gsettings/kerberos buildInputs and the
  `XDG_DATA_DIRS` export are gated; portable `ln -s SRC DIR` instead of the
  GNU-only `ln -s -t`. Also wraps `bin/chromedriver` (a darwin-only build
  target, emitted top-level by the mac gn build) with `--browser-path` baked
  in, pairing driver and browser by construction.

## Darwin patches (`patches/`, wired in `common.nix` under `isDarwin`)

| Patch | Fixes |
|---|---|
| `chromium-darwin-mac-target-triple.patch` | cosmetic cc-wrapper target warning: `--target=<arch>-apple-macos` → `apple-darwin` (clang aliases; behavior-preserving) |
| `chromium-darwin-pkg-config-nix-store.patch` | `pkg-config.py`'s `RewritePath()` rebased every absolute `-L`/`-I` under the macOS SDK sysroot → `/nix/store/…/lib` became `<sysroot>/nix/store/…/lib` → `ld64.lld: directory not found` (wall at 79%). Now nix-store paths are returned untouched. |
| `chromium-darwin-disable-mac-lib-verify.patch` | `verify_dynamic_libraries.py` enforces the official-build policy (Apple system libs only; allowlists not extendable without security-team sign-off) — impossible with nix-store dylibs. Sets `verify_dynamic_libraries = false` (wall at 98.9%). |

## Known limitations

- **Not hermetic**: needs host Xcode. The chromium derivation opts out of the
  sandbox via `__noChroot`, which requires `sandbox = relaxed` (strict
  `sandbox = true` rejects it); everything else stays sandboxed.
- Smoke-tested **headless only**; GUI mode untested.
- Built with defaults (chromium, not ungoogled; `enableWideVine = false`).
- Tracks the nixpkgs chromium snapshot at copy time; rebasing onto newer
  nixpkgs means re-applying this diff — it is the porting map.

## Build-wall history (for future rebases)

1. eval graph — Rosetta Stone `mac` entry + ~24 Linux-only deps gated
2. gn toolchain/flags — mac toolchain selection, v4l2/pulseaudio/pipewire/
   libffi gating, deployment targets
3. platform binary paths — node/typescript/ANGLE shader cache/dsymutil/mig
4. crubit — `cc_bindings_from_rs` missing `LC_RPATH` (dyld abort)
5. **79%** — pkg-config sysroot `-L` mangling (patch above)
6. **98.9%** — `verify_dynamic_libraries` policy (patch above)
7. installPhase — Linux layout (`locales`, bare `chrome`) → darwin bundle branch
8. output registration — missing `sandbox` output dir on mac
