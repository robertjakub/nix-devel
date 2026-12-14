# nix-devel

oom's Nix playground: packages and NixOS modules.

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

Use the packages directly:

```nix
environment.systemPackages = [
  inputs.nix-devel.packages.${pkgs.system}.checkmate-server
];
```

Or through the overlay, which exposes them under `pkgs.dev`:

```nix
{
  nixpkgs.overlays = [ inputs.nix-devel.overlays.default ];
  environment.systemPackages = [ pkgs.dev.checkmate-server ];
}
```

## Packages and modules

| Package | Module | Docs |
| --- | --- | --- |
| `checkmate-server` | `services.dev.checkmate-server` | [docs/checkmate-server.md](docs/checkmate-server.md) |
| `checkmate-capture` | `services.dev.checkmate-capture` | [docs/checkmate-capture.md](docs/checkmate-capture.md) |
| `traefik-proxy-admin` | `services.dev.traefik-proxy-admin` | [docs/traefik-proxy-admin.md](docs/traefik-proxy-admin.md) |
| `nxlog-ce` | `services.dev.nxlog-ce` | [docs/nxlog-ce.md](docs/nxlog-ce.md) |
| `passcore` (Linux only) | `services.dev.passcore` | [docs/passcore.md](docs/passcore.md) |
| `xcc` | none (build tool) | [docs/xcc.md](docs/xcc.md) |

`xcc` is the XML parser generator that the `nxlog-ce` build uses. It is packaged on its own so other derivations can use it too.

## Build a package

```sh
nix build .#checkmate-server
nix build .#checkmate-capture
nix build .#traefik-proxy-admin
nix build .#nxlog-ce
nix build .#xcc
nix build .#passcore   # Linux only
```

## Checks

The NixOS VM tests run on Linux only:

```sh
nix build .#checks.x86_64-linux.checkmate-server
```

The `mongodb-ce` dependency is unfree, so tests that use it need `NIXPKGS_ALLOW_UNFREE=1`.
