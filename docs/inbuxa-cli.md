# inbuxa-cli

Command-line admin client for the inbuxa mail server (registries, settings apply). This flake packages it as a plain binary; it does not provide a NixOS module.

## Build

```sh
nix build .#inbuxa-cli
```

The binary is `result/bin/inbuxa-cli`.

## Use in a derivation or shell

```nix
{
  environment.systemPackages = [ inputs.nix-devel.packages.${pkgs.system}.inbuxa-cli ];
}
```

or, with the overlay:

```nix
{
  nixpkgs.overlays = [ inputs.nix-devel.overlays.default ];
  environment.systemPackages = [ pkgs.dev.inbuxa-cli ];
}
```

## Source

Built from the upstream `inbuxa-cli` tag `v27.1-rc.3` on `git.coffeylabs.org`.
