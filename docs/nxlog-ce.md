# services.dev.nxlog-ce

NixOS module for NXLog Community Edition, a multi-platform log collector. The service runs `nxlog` in the foreground under systemd and checks the configuration before every start.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.nxlog-ce ];
}
```

## Examples

Default config path (`/etc/nxlog/nxlog.conf`):

```nix
{
  services.dev.nxlog-ce.enable = true;
}
```

Config kept outside `/etc`, for example a file managed by your secrets tooling:

```nix
{
  services.dev.nxlog-ce = {
    enable = true;
    configFile = "/run/secrets/nxlog.conf";
  };
}
```

## Config file

`configFile` must be an absolute path on the host. It is not copied into the Nix store, so it can contain secrets. The file is checked with `nxlog -v` before the service starts, and a syntax error stops the unit.

The service restarts when the path string changes. If you only edit the file contents, reload instead:

```sh
systemctl reload nxlog-ce
```

## Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `enable` | bool | `false` | Enable the NXLog service. |
| `package` | package | `pkgs.callPackage ../pkgs/nxlog-ce/package.nix { }` | NXLog CE package to run. |
| `configFile` | absolute path | `/etc/nxlog/nxlog.conf` | Path to the NXLog configuration file. |

## Checking a config by hand

```sh
nxlog -v -c /etc/nxlog/nxlog.conf
```

## Notes

- The unit runs as root. NXLog's own configuration decides privilege dropping; this is not yet verified against the running service.
- Runtime directories `/run/nxlog`, `/var/lib/nxlog` and `/var/log/nxlog` are created by systemd.
- The package is upstream NXLog CE 3.2.2329 and builds on Unix platforms only (`meta.platforms = lib.platforms.unix`). Build it with `nix build .#nxlog-ce`. It uses `xcc` at build time.
