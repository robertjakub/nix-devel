# future-cyan-hyprcursor

Package for the Future Cyan cursor theme in Hyprcursor format. It installs the theme into `$out/share/icons`. No NixOS or Home Manager module is provided.

## Build

```sh
nix build .#future-cyan-hyprcursor
```

## Installed files

The package copies the upstream `Future-Cyan-Hyprcursor_Theme` directory into:

```
$out/share/icons/Future-Cyan-Hyprcursor_Theme
```

The theme name to use is `Future-Cyan-Hyprcursor_Theme`.

## Usage

The package does not set the cursor theme. The consumer must choose it.

Example only, on NixOS, installing the package system-wide:

```nix
{ pkgs, inputs, ... }:
{
  environment.systemPackages = [
    inputs.nix-devel.packages.${pkgs.system}.future-cyan-hyprcursor
  ];
}
```

Example only, with Home Manager:

```nix
{ pkgs, inputs, ... }:
{
  home.packages = [
    inputs.nix-devel.packages.${pkgs.system}.future-cyan-hyprcursor
  ];
}
```

After installing, set the theme name `Future-Cyan-Hyprcursor_Theme` in your compositor or session configuration. For Hyprland, the usual approach is the `HYPRCURSOR_THEME` environment variable. This is general Hyprcursor/Hyprland behavior and is not defined in the package files.

## Package

`nix/pkgs/future-cyan-hyprcursor/package.nix`

- Upstream: <https://gitlab.com/Pummelfisch/future-cyan-hyprcursor> (`meta.homepage`)
- Source: pinned to a commit of the GitLab repository (version `unstable-cf4126d`)
- License: GPL-3.0-only (`lib.licenses.gpl3Only`)
- Platforms: all (`lib.platforms.all`)
- Maintainer listed in `meta`: `robertjakub`
- The build has no configure or build phase (`dontConfigure`, `dontBuild`). It only copies the theme directory.

## Notes

- The package file does not define the theme's internal structure. The install step assumes the upstream repository has a top-level `Future-Cyan-Hyprcursor_Theme` directory.
- The `HYPRCURSOR_THEME` variable and the Home Manager and NixOS snippets above are examples. They are not taken from the repository's Nix files and were not tested here.
