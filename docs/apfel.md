# apfel

apfel exposes Apple Intelligence's on-device model (FoundationModels) as a UNIX command, an OpenAI-compatible local server, and an interactive chat. Everything runs on the Mac; no API keys, no network calls for inference. The package builds upstream [Arthur-Ficial/apfel](https://github.com/Arthur-Ficial/apfel) v1.20.0 from source.

This package has no NixOS module. It has a nix-darwin module (`services.dev.apfel`) that runs the server as a per-user LaunchAgent.

## Import

```nix
{
  imports = [ inputs.nix-devel.darwinModules.apfel ];
}
```

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the apfel OpenAI-compatible server. |
| `package` | `pkgs.callPackage ../pkgs/apfel/package.nix { }` | apfel package to run. |
| `host` | `"127.0.0.1"` | Address the server binds to. |
| `port` | `11434` | Port the server listens on. |
| `extraArgs` | `[ ]` | Additional arguments passed to `apfel --serve`, for example `[ "--token-auto" ]`. |

The agent runs only in the logged-in user's session (Apple Intelligence requires it). Its stdout and stderr are appended to `~/Library/Logs/apfel.log`.

## Requirements

- Apple Silicon Mac, macOS 26 or newer, with Apple Intelligence enabled.
- `aarch64-darwin` only. The package is not offered for Linux.

## Build

```sh
nix build .#apfel
./result/bin/apfel --version
./result/bin/apfel --model-info
```

The build uses the host Command Line Tools (Swift 6.4, macOS 27 SDK) instead of a Nix-provided toolchain, because the Nix sandbox has no Swift compiler and FoundationModels needs the system SDK. It also fetches the SwiftPM dependencies from GitHub during the build; their output is pinned by hash, so the result is reproducible even though the fetch is not sandboxed.

## Use

```sh
apfel "What is the capital of Austria?"
echo "hello from pipe" | apfel "Repeat the input exactly, nothing else."
apfel -o json "Say ok"
apfel --chat
apfel --serve            # OpenAI-compatible server on localhost:11434
```

Run `apfel --help` for the full option list.

## Use in a derivation

```nix
{
  environment.systemPackages = [ inputs.nix-devel.packages.${pkgs.system}.apfel ];
}
```

or, with the overlay:

```nix
{
  nixpkgs.overlays = [ inputs.nix-devel.overlays.default ];
  environment.systemPackages = [ pkgs.dev.apfel ];
}
```

## Packaging notes

- Fixup (strip, man page gzip, shebang patching) is disabled. Those steps rely on GNU `find`, `cut` and `stat` flags that the macOS build host does not provide, and a Swift binary needs none of them.
- The SwiftPM dependency derivation (`apfel-swift-deps`) runs with `--disable-sandbox`, because SwiftPM's manifest compile otherwise calls `sandbox-exec`, which cannot run inside the Nix build sandbox.
- The build sets `__noChroot` and clears the stdenv's `SDKROOT` / `NIX_*` compiler flags, so it depends on the host Xcode/Command Line Tools installation.
- Bumping the version requires updating `version`, the source `hash`, and the dependency `outputHash` (the output of `apfel-swift-deps` changes whenever `Package.resolved` does).

## Source

Fetched from GitHub at tag `v1.20.0`.
