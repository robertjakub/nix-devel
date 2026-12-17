# services.dev.inbuxa-webmail

NixOS module for the inbuxa webmail, a JMAP webmail client for the inbuxa mail server. It is a Node service, and with `webServer` set it gets a TLS front.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.inbuxa-webmail ];
}
```

## Example

```nix
{
  services.dev.inbuxa-webmail = {
    enable = true;
    mailServerUrl = "https://mail.example.com";
    webServer = "caddy";
    domain = "mail.example.org";
    credentials = {
      APP_SECRET = "/run/secrets/webmail-app-secret";
      OAUTH_CLIENT_SECRET = "/run/secrets/webmail-oauth";
    };
  };
}
```

`APP_SECRET` is mandatory. The server runs with `NODE_ENV=production` and refuses to start without it, so the module asserts it at rebuild time.

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the service. |
| `package` | `pkgs.callPackage ../pkgs/inbuxa-webmail/package.nix { }` | Package to run. |
| `host` | `"127.0.0.1"` | Listen address. |
| `port` | `8080` | Listen port. |
| `mailServerUrl` | required | URL of the inbuxa mail server (`MAIL_SERVER_URL`). |
| `webServer` | `"none"` | `caddy`, `nginx` or `none`. |
| `domain` | `null` | Virtual host name. Required when `webServer` is not `none`. Also the source of the `publicUrl` default. |
| `publicUrl` | `https://<domain>` | Public URL of the webmail. |
| `adminUrl` | `null` | Admin console URL. Defaults to `https://<domain>` when `services.dev.inbuxa-admin` is enabled and hosted. |
| `credentials` | `{ }` | Secret files, passed as `<NAME>_FILE` through systemd `LoadCredential`. `APP_SECRET` is required. |
| `settings` | `{ }` | Extra environment variables: `SESSION_BACKEND`, `SESSION_FILE`, `BASE_PATH`, and others. |
| `openFirewall` | `false` | With `webServer = "none"`, open `port` in the firewall. With a proxy, ports 80 and 443 are opened instead. |

Credentials: `APP_SECRET` (required). `APP_SECRET_PREVIOUS` holds the previous secret during rotation, so users stay logged in. `OAUTH_CLIENT_SECRET` enables single sign-on with the mail server.

## Notes

- The unit is `inbuxa-webmail.service`. It uses `DynamicUser` with standard hardening and drops all capabilities.
- Secrets from `credentials` appear under `/run/credentials/inbuxa-webmail.service`, and each `<NAME>_FILE` variable points there.
