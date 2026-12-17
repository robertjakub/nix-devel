# services.dev.traefik-proxy-admin

NixOS module for Traefik Proxy Admin, a web admin panel for Traefik.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.traefik-proxy-admin ];
}
```

## Examples

Minimal (PostgreSQL must be reachable at the URI in `databaseURIFile`):

```nix
{
  services.dev.traefik-proxy-admin = {
    enable = true;
    databaseURIFile = "/run/secrets/tpa-db-uri";
    adminAuthSecretFile = "/run/secrets/tpa-admin-secret";
  };
}
```

Custom listen address and port:

```nix
{
  services.dev.traefik-proxy-admin = {
    enable = true;
    databaseURIFile = "/run/secrets/tpa-db-uri";
    adminAuthSecretFile = "/run/secrets/tpa-admin-secret";
    settings = {
      PORT = 4321;
      HOSTNAME = "127.0.0.1";
    };
  };
}
```

Generate the admin secret with `openssl rand -base64 48`.

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the service. |
| `package` | `pkgs.callPackage ../pkgs/traefik-proxy-admin/package.nix { }` | Package to run. |
| `user` | `"traefik-proxy-admin"` | Service user. The module creates it when left at the default. |
| `environmentFile` | `null` | Extra environment file, loaded before the generated settings. |
| `databaseURIFile` | required | PostgreSQL URI file (string path, not a Nix path). |
| `adminAuthSecretFile` | required | Admin auth secret file (string path, not a Nix path). |
| `settings.PORT` | `4321` | Listen port. |
| `settings.HOSTNAME` | `"0.0.0.0"` | Listen address. |
| `settings.ADMIN_AUTH_PROVIDER` | `"local"` | `local` or `sso`. |
| `settings.ADMIN_COOKIE_SECURE` | `true` | Mark the admin cookie Secure. Use `false` only for plain-HTTP testing. |

Other `settings.*` keys are written to the environment file as-is.

## Notes

- Secrets are passed through systemd `LoadCredential`.
- The service uses `StateDirectory = "traefik-proxy-admin"`.
- The package is upstream `I-am-PUID-0/traefik-proxy-admin` tag `v1.24.1`, built with pnpm 10 and Node 26. Build it with `nix build .#traefik-proxy-admin`. On Darwin the build sets `__noChroot`.
- The `traefik-proxy-admin` VM test needs `NIXPKGS_ALLOW_UNFREE=1`. It has not been run, and its HTTP check is unverified against upstream.
