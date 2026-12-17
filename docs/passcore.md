# services.dev.passcore

NixOS module for PassCore, a self-service password change web app for Active Directory. The service runs the .NET 10 build of [unosquare/passcore](https://github.com/unosquare/passcore) (pinned to upstream `6948c23`) under systemd, as the `passcore` system user.

PassCore is packaged for Linux only (`meta.platforms = lib.platforms.linux`), and the flake exposes `passcore` only on Linux.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.passcore ];
}
```

## Examples

Minimal setup. The LDAP password is read from a file outside the Nix store:

```nix
{
  services.dev.passcore = {
    enable = true;
    LDAPPasswordFile = "/run/secrets/passcore-ldap-password";
    settings = {
      AppSettings__LdapHostnames__0 = "dc.example.com";
      AppSettings__LdapUsername = "svc-passcore@example.com";
      AppSettings__LdapSearchBase = "DC=example,DC=com";
      AppSettings__DefaultDomain = "example";
    };
  };
}
```

Serve it on the LAN behind a reverse proxy, and open the firewall for the port:

```nix
{
  services.dev.passcore = {
    enable = true;
    bind = "0.0.0.0";
    port = 9038;
    openFirewall = true;
    LDAPPasswordFile = "/run/secrets/passcore-ldap-password";
  };
}
```

## Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `enable` | bool | `false` | Enable the PassCore service. |
| `package` | package | `pkgs.callPackage ../pkgs/passcore/package.nix { }` | PassCore package to run. |
| `port` | port | `9038` | Port PassCore listens on. |
| `bind` | string | `"127.0.0.1"` | Address PassCore binds to. |
| `openFirewall` | bool | `false` | Open `port` in the NixOS firewall. |
| `settings` | attrs of strings | `{ }` | Extra environment variables for PassCore. Use the ASP.NET `__` naming for nested keys. |
| `settingsFile` | path | `${package}/appsettings.json.default` | Base `appsettings.json`, installed as `/etc/passcore/appsettings.json` (owner `passcore`, mode `0400`). |
| `LDAPPasswordFile` | absolute path | (required) | File holding the LDAP bind password. It is loaded through systemd credentials and is not copied into the store. |

## Settings

Put non-secret LDAP settings in `settings` (or in a file set through `settingsFile`). The keys come from the `AppSettings` section of `appsettings.json`:

| Key | Default in package | Notes |
| --- | --- | --- |
| `AppSettings__LdapHostnames__0` | `ad.domain.local` | Domain controller host. Add `__1`, `__2` for more. |
| `AppSettings__LdapPort` | `389` | |
| `AppSettings__LdapSearchBase` | `DC=domain,DC=local` | Must be replaced with your domain. |
| `AppSettings__LdapUsername` | `Administrator@domain.local` | Service account used for the password change. |
| `AppSettings__LdapSearchFilter` | `(sAMAccountName={Username})` | |
| `AppSettings__LdapStartTls` | `true` | |
| `AppSettings__LdapSecureSocketLayer` | `false` | Use LDAPS instead of StartTLS if set. |
| `AppSettings__LdapIgnoreTlsValidation` | `true` | See the warning below. |
| `AppSettings__DefaultDomain` | `domain` | |
| `AppSettings__RestrictedADGroups__0` | `Administrators`, `Domain Admins`, `Enterprise Admins` | Accounts in these groups cannot change their password. |

The module sets `Kestrel__Endpoints__MyHttpEndpoint__Url` from `bind` and `port`. The package's default `appsettings.json` still says `127.0.0.1:8080`; the module value overrides it.

## Security

- `AppSettings__LdapIgnoreTlsValidation` defaults to `true` in the shipped config, which disables certificate checks on the LDAP connection. Set it to `false` once the domain controller's certificate chain is trusted on the host.
- Put the LDAP password only in `LDAPPasswordFile`. Values in `settings` end up in the world-readable Nix store.

## Checking the service

```sh
systemctl status passcore
journalctl -u passcore -b
curl -sI http://127.0.0.1:9038/
```

## Notes

- The unit runs as the `passcore` system user, with `LoadCredential` for the password, `ProtectSystem = "strict"` and no shell access. The app's writable paths have not been checked yet.
- The web UI is served from `wwwroot` inside the package; the client bundle is built by a separate npm derivation.
- The package is built against .NET 10 because upstream's last tag (`4.2.4`) targets netcoreapp3.1, which is EOL. The source is upstream `master` at `6948c23`, which targets net6.0; the package retargets it to net10.0 at build time.
