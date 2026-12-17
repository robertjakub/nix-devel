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
        nix-devel.nixosModules.checkmate-server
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
| `checkmate-backend`, `checkmate-frontend` | `services.dev.checkmate-server` | [docs/checkmate-server.md](docs/checkmate-server.md) |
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

`xcc` is the XML parser generator that the `nxlog-ce` build uses. It is packaged on its own so other derivations can use it too.

The `inbuxa-*` packages come from the inbuxa mail stack (server, admin console, webmail, CLI). The server, admin and webmail each have a NixOS module; the CLI is a plain binary.

`apfel` builds [Arthur-Ficial/apfel](https://github.com/Arthur-Ficial/apfel) from source. It is exposed only on Darwin. It needs an Apple Silicon Mac with macOS 26+ and Apple Intelligence, and it uses the host Command Line Tools rather than a Nix toolchain, so it is impure by design.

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
```

## Checks

The NixOS VM tests run on Linux only:

```sh
nix build .#checks.x86_64-linux.checkmate-server
```

The `mongodb-ce` dependency is unfree, so tests that use it need `NIXPKGS_ALLOW_UNFREE=1`.
