# xcc

XCC (XML Compiler-Compiler) generates XML format parsers from `.xcc` grammar files. This flake packages it as a build-time tool; it does not provide a NixOS module.

NXLog CE uses it to generate `src/modules/processor/pattern/patterndb_parser.c` from `.xcc` input during its build, so `nxlog-ce` lists `xcc` in `nativeBuildInputs`.

## Build

```sh
nix build .#xcc
```

The binary is `xcc`, and it is built against `expat`.

## Use in a derivation

Add it from the flake or the overlay:

```nix
{
  nativeBuildInputs = [ inputs.nix-devel.packages.${pkgs.system}.xcc ];
}
```

or, with the overlay:

```nix
{
  nativeBuildInputs = [ pkgs.dev.xcc ];
}
```

## Source

Version `0.6.3`. The tarball is fetched from `plasma-gate.weizmann.ac.il`. The host rejects requests without a browser-like `User-Agent`, so the package sends one. If the fetch fails with an HTTP error, check that header first.
