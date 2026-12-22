# splash

splash is a local inference engine for Apple silicon: it runs coding agents and OpenAI- or Anthropic-compatible applications on a single Mac, combining DFlash2 speculative decoding with Metal kernels, continuous batching and automatic memory management. The package builds upstream [incoai/splash](https://github.com/incoai/splash) 1.9.1 from source: the Metal kernels and the C++ engine with the host Xcode toolchain, and the release's Python runtime — the standalone CPython distribution the releases ship, with `install/requirements.txt` installed into it.

This package has no NixOS module and no nix-darwin module; it is a plain CLI package, the runtime the [Homebrew formula](https://github.com/incoai/homebrew-tap) installs. The desktop app (`Splash.dmg`) is not packaged.

## Requirements

- Apple Silicon Mac, macOS 26.4 or newer; the engine refuses older systems at startup.
- Xcode 26 or newer at `/Applications/Xcode.app`, with the Metal toolchain component installed. Command Line Tools alone are not enough: the Metal compiler is a component of Xcode 26+, which Xcode fetches from Apple when it is missing:

  ```sh
  xcodebuild -downloadComponent MetalToolchain
  ```

- `aarch64-darwin` only. The package is not offered for Linux.

## Build

```sh
nix build .#splash
./result/bin/splash --version
./result/bin/splash serve --model unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_M
```

The first `serve` run downloads the model and its matching DFlash2 draft; later starts reuse both (see upstream's [storage requirements](https://github.com/incoai/splash/blob/1.9.1/docs/server.md)).

The build uses the host Xcode toolchain (`clang++`, `metal`, `metallib`) instead of a Nix-provided one, because the Metal compiler and the macOS SDK frameworks are not available inside the Nix sandbox. Like `apfel`, it sets `__noChroot` and depends on the host installation. The Python dependencies are fetched from PyPI during the build; their output is pinned by hash, so the result is reproducible even though the fetch is not sandboxed.

## Use

```sh
splash serve --model unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_M   # server on 127.0.0.1:8000
splash opencode        # or: splash claude / splash codex / splash hermes / splash pi

curl http://127.0.0.1:8000/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model": "unsloth/Qwen3.8-27B-GGUF:UD-Q4_K_M",
       "messages": [{"role": "user", "content": "Hello"}]}'
```

Run `splash --help` for the full option list. Shell completions install under `$out/share` for zsh, bash and fish; point your shell's completion paths there (or let your package manager wire them up).

The packaged runtime keeps its models and serve records in `~/Library/Application Support/Splash`, as the releases do (`release.json` marks the tree as packaged, so nothing is written into the store path); `SPLASH_DATA_DIR` moves them.

## Use in a derivation

```nix
{
  environment.systemPackages = [ inputs.nix-devel.packages.${pkgs.system}.splash ];
}
```

or, with the overlay:

```nix
{
  nixpkgs.overlays = [ inputs.nix-devel.overlays.default ];
  environment.systemPackages = [ pkgs.dev.splash ];
}
```

## Packaging notes

- The runtime layout is the one `dev/tools/package.py` stages for the release archives: `install/`, `server/`, `engine/` (the built binary and its metallibs), `release.json`, `python/`. `bin/splash` wraps the launcher the way the Homebrew formula does.
- The interpreter is the pinned standalone CPython distribution the releases ship (`pythonRuntime`, the same one `dev/tools/package.py` pins as `PYTHON_URL`/`PYTHON_SHA256`). The dependency derivation (`splash-python-deps`) installs `install/requirements.txt` into it with pip wheels only, and compiles the bytecode with unchecked-hash invalidation, so the result is relocatable and the fetched wheels are pinned by hash.
- The engine build records each output's configuration and derives the build identity with `dev/tools/build_config.py` and `dev/tools/build_identity.py`; both are stdlib-only and run under the Nix `python3` from `nativeBuildInputs`.
- Fixup (strip, man page gzip, shebang patching) is disabled, as for `apfel`: those steps rely on GNU `find`, `cut` and `stat` flags that the macOS build host does not provide, and neither the engine nor the interpreter needs them.
- The build sets `__noChroot`, clears the stdenv's `SDKROOT` / `NIX_*` compiler flags, and points `DEVELOPER_DIR` at `/Applications/Xcode.app`, so the host's `xcode-select` may stay on Command Line Tools.
- Bumping the version requires updating `version`, the source `hash`, and the dependency `outputHash` (it changes whenever `install/requirements.txt` does). A release that moves the bundled interpreter also moves `PYTHON_URL`/`PYTHON_SHA256` in `dev/tools/package.py`; update `pythonRuntime` to match.

## Source

Fetched from GitHub at tag `1.9.1`.
