# nix-devel

oom's Nix playground: packages, NixOS modules and nix-darwin modules.

## Import the flake

Add it as an input in your `flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nix-devel.url = "github:robertjakub/nix-devel";
  };

  outputs = { self, nixpkgs, nix-devel }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        nix-devel.nixosModules.checkmate-backend
        nix-devel.nixosModules.checkmate-frontend
        ./configuration.nix
      ];
    };
  };
}
```

On macOS, use the nix-darwin module instead (`darwinModules` and `nixosModules` are separate outputs):

```nix
{
  inputs.nix-devel.url = "github:robertjakub/nix-devel";

  outputs = { self, nixpkgs, darwin, nix-devel }: {
    darwinConfigurations.mymac = darwin.lib.darwinSystem {
      system = "aarch64-darwin";
      modules = [
        nix-devel.darwinModules.apfel
        {
          services.dev.apfel.enable = true;
        }
      ];
    };
  };
}
```

Use the packages directly:

```nix
environment.systemPackages = [
  inputs.nix-devel.packages.${pkgs.system}.checkmate-backend
  inputs.nix-devel.packages.${pkgs.system}.checkmate-frontend
];
```

Or through the overlay, which exposes them under `pkgs.dev`:

```nix
{
  nixpkgs.overlays = [ inputs.nix-devel.overlays.default ];
  environment.systemPackages = [ pkgs.dev.checkmate-backend pkgs.dev.checkmate-frontend ];
}
```

## Packages and modules

| Package | Module | Docs |
| --- | --- | --- |
| `checkmate-backend` | `services.dev.checkmate-backend` | [docs/checkmate.md](docs/checkmate.md) |
| `checkmate-frontend` | `services.dev.checkmate-frontend` | [docs/checkmate.md](docs/checkmate.md) |
| `checkmate-capture` | `services.dev.checkmate-capture` | [docs/checkmate-capture.md](docs/checkmate-capture.md) |
| `traefik-proxy-admin` | `services.dev.traefik-proxy-admin` | [docs/traefik-proxy-admin.md](docs/traefik-proxy-admin.md) |
| `nxlog-ce` | `services.dev.nxlog-ce` | [docs/nxlog-ce.md](docs/nxlog-ce.md) |
| `passcore` (Linux only) | `services.dev.passcore` | [docs/passcore.md](docs/passcore.md) |
| `inbuxa-server` | `services.dev.inbuxa-server` | [docs/inbuxa-server.md](docs/inbuxa-server.md) |
| `inbuxa-admin` | `services.dev.inbuxa-admin` | [docs/inbuxa-admin.md](docs/inbuxa-admin.md) |
| `inbuxa-webmail` | `services.dev.inbuxa-webmail` | [docs/inbuxa-webmail.md](docs/inbuxa-webmail.md) |
| `inbuxa-cli` | none (CLI) | [docs/inbuxa-cli.md](docs/inbuxa-cli.md) |
| `xcc` | none (build tool) | [docs/xcc.md](docs/xcc.md) |
| `apfel` (macOS only) | `services.dev.apfel` (nix-darwin) | [docs/apfel.md](docs/apfel.md) |
| `splash` (macOS only) | none (CLI) | [docs/splash.md](docs/splash.md) |
| `chrome-for-testing` | none (browser binary) | [docs/chrome-for-testing.md](docs/chrome-for-testing.md) |
| `chromium-headless` | none (CLI) | [docs/chrome-for-testing.md](docs/chrome-for-testing.md) |
| `chromedriver` | none (WebDriver) | [docs/chromedriver.md](docs/chromedriver.md) |
| `shuffle-backend` | `services.dev.shuffle-backend` | [docs/shuffle.md](docs/shuffle.md) |
| `shuffle-frontend` | `services.dev.shuffle-frontend` | [docs/shuffle.md](docs/shuffle.md) |
| `shuffle-orborus` | `services.dev.shuffle-orborus` | [docs/shuffle-orborus.md](docs/shuffle-orborus.md) |
| `shuffle-worker` | `services.dev.shuffle-worker` | [docs/shuffle-worker.md](docs/shuffle-worker.md) |
| `future-cyan-hyprcursor` | none (cursor theme) | [docs/future-cyan-hyprcursor.md](docs/future-cyan-hyprcursor.md) |

`xcc` is the XML parser generator that the `nxlog-ce` build uses. It is packaged on its own so other derivations can use it too.

The `shuffle-*` packages make up the Shuffle SOAR platform. `services.dev.shuffle-backend` and `services.dev.shuffle-frontend` run the backend and frontend, and `services.dev.shuffle-orborus` runs Orborus, which executes workflows (orchestrator) or monitors a host (sensor). Each can run on its own host.

The `inbuxa-*` packages come from the inbuxa mail stack (server, admin console, webmail, CLI). The server, admin and webmail each have a NixOS module; the CLI is a plain binary.

`apfel` builds [Arthur-Ficial/apfel](https://github.com/Arthur-Ficial/apfel) from source. It is exposed only on Darwin. It needs an Apple Silicon Mac with macOS 26+ and Apple Intelligence, and it uses the host Command Line Tools rather than a Nix toolchain, so it is impure by design.

`splash` builds [incoai/splash](https://github.com/incoai/splash) from source: the CLI runtime the Homebrew formula ships, the desktop app aside. It is exposed only on Darwin. It needs an Apple Silicon Mac with macOS 26.4+ and Xcode 26+ whose Metal toolchain component is installed (`xcodebuild -downloadComponent MetalToolchain`), and it builds the Metal kernels and engine with the host Xcode toolchain rather than a Nix one, so it is impure by design, like `apfel`.

`chrome-for-testing` fetches Google's prebuilt Chrome for Testing binaries for Linux and macOS instead of building Chromium from source; `chromium-headless` is the same browser in headless mode. The license is unfree, so building them needs `NIXPKGS_ALLOW_UNFREE=1`. `chromedriver` is the version-matched WebDriver driver, packaged the same way.

The `services.dev.apfel` module runs `apfel --serve` as a per-user LaunchAgent, because Apple Intelligence is only available in the logged-in user's session. Logs go to `~/Library/Logs/apfel.log`.

## Build a package

```sh
nix build .#checkmate-backend
nix build .#checkmate-frontend
nix build .#checkmate-capture
nix build .#traefik-proxy-admin
nix build .#nxlog-ce
nix build .#xcc
nix build .#passcore   # Linux only
nix build .#inbuxa-server
nix build .#inbuxa-admin
nix build .#inbuxa-webmail
nix build .#inbuxa-cli
nix build .#apfel      # aarch64-darwin only
nix build .#splash     # aarch64-darwin only
nix build .#chrome-for-testing
nix build .#chromium-headless
nix build .#chromedriver
nix build .#shuffle-backend
nix build .#shuffle-frontend
nix build .#shuffle-orborus
nix build .#shuffle-worker
nix build .#future-cyan-hyprcursor
```

## Checks

The NixOS VM tests run on Linux only:

```sh
nix build .#checks.x86_64-linux.checkmate-single-host
```

The `mongodb-ce` dependency is unfree, so tests that use it need `NIXPKGS_ALLOW_UNFREE=1`.
