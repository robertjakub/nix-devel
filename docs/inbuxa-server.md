# services.dev.inbuxa-server

NixOS module for the inbuxa mail server, a Stalwart fork. It runs the server as a dedicated `inbuxa` user, with the config either given inline (`settings`), supplied as a file (`configFile`), or created by the first-boot setup wizard.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.inbuxa-server ];
}
```

## Examples

First boot, with the setup wizard on port 8080:

```nix
{
  services.dev.inbuxa-server = {
    enable = true;
    openFirewall = true;
  };
}
```

Declarative config, fronted by Caddy for TLS on the HTTP/JMAP listener:

```nix
{
  services.dev.inbuxa-server = {
    enable = true;
    settings.server.hostname = "mail.example.com";
    webServer = "caddy";
    domain = "mail.example.com";
    openFirewall = true;
    credentials.RECOVERY_ADMIN = "/run/secrets/inbuxa-recovery-admin";
  };
}
```

`settings` takes the full Stalwart TOML semantics; anything you put there is rendered to a read-only config file in the store.

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the service. |
| `package` | `pkgs.callPackage ../pkgs/inbuxa-server/package.nix { }` | Package to run. |
| `autoUpgrade` | `true` | Run `--upgrade-store` before start, so a pending store migration is applied as its own start step. |
| `configFile` | `null` | Config file used as-is. Keep it writable for the setup wizard. Cannot be combined with `settings`. |
| `settings` | `{ }` | Config rendered to TOML in the store. Cannot be combined with `configFile` (assertion). |
| `openFirewall` | `false` | Open `firewallPorts`. |
| `firewallPorts` | SMTP, IMAP, POP3, HTTP(S), ManageSieve | Ports opened when `openFirewall` is set. |
| `webServer` | `"none"` | `caddy`, `nginx` or `none`. Fronts the HTTP/JMAP/admin listener with TLS. |
| `domain` | `null` | Virtual host name. Required when `webServer` is not `none`. |
| `httpPort` | `8080` | Port the fronting web server forwards to on `127.0.0.1`. It must match the HTTP listener port in `settings`/`configFile`. |
| `credentials` | `{ }` | Attribute set of secret files, passed as `INBUXA_<NAME>_FILE` through systemd `LoadCredential`. |
| `environment` | `{ }` | Extra plain environment variables. |
| `adminUrl` | `null` | `INBUXA_ADMIN_URL`. Defaults to `https://<domain>` when `services.dev.inbuxa-admin` is enabled and hosted. |
| `webmailUrl` | `null` | `INBUXA_WEBMAIL_URL`. Defaults to `https://<domain>` when `services.dev.inbuxa-webmail` is enabled and hosted. |

Known `credentials` names: `RECOVERY_ADMIN`, `WEBMAIL_CLIENT_SECRET`, `RELAY_JOIN_TOKEN`, `RELAY_KEY`, `EXPORT_S3_ACCESS_KEY`, `EXPORT_S3_SECRET_KEY`.

Config resolution order: `configFile`, then `settings`, then `/var/lib/inbuxa/config.toml` (wizard-managed).

## Notes

- With `webServer` set, the module trusts the proxy for `X-Forwarded-For` (`INBUXA_MAIL_PROXY_TRUSTED_NETWORKS = 127.0.0.1`). Override it via `environment`.
- Mail listeners keep their own TLS from the config. `webServer` covers HTTP, JMAP and admin only.
- A root pre-start step fixes wrong ownership and modes under `/var/lib/inbuxa` on every start. It only changes metadata, never copies data.
- With `autoUpgrade` (default), `TimeoutStartSec` is `1h` to allow long store migrations.
- In a cluster, a non-rolling-safe upgrade step waits for the other nodes and refuses to run while they are still up. Stop them first.
- The unit is `inbuxa-server.service`. It runs as the static system user `inbuxa` (not `DynamicUser`), and the server keeps only `CAP_NET_BIND_SERVICE`.
