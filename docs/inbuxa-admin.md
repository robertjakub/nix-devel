# services.dev.inbuxa-admin

NixOS module for the inbuxa admin console, a static SPA. The module bakes the deployment's `api-base-url` and `oauth-client-id` into `index.html` at build time, in a small copy derivation. Changing those values does not rebuild the npm build.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.inbuxa-admin ];
}
```

## Examples

Hosted by Caddy, same-origin with `/api/*` proxied to the mail server:

```nix
{
  services.dev.inbuxa-admin = {
    enable = true;
    webServer = "caddy";
    domain = "admin.example.com";
  };
}
```

Browser calls the mail server directly (the server must allow this origin in its CORS config):

```nix
{
  services.dev.inbuxa-admin = {
    enable = true;
    webServer = "caddy";
    domain = "admin.example.com";
    apiBaseUrl = "https://mail.example.com";
    oauthClientId = "console";
  };
}
```

Serving it from your own web server, using the read-only `servedRoot` output:

```nix
{
  services.dev.inbuxa-admin.enable = true;
  services.nginx.virtualHosts."admin.example.com".root =
    config.services.dev.inbuxa-admin.servedRoot;
}
```

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the module. With `webServer = "none"` it only builds the console and exposes `servedRoot`. |
| `package` | `pkgs.callPackage ../pkgs/inbuxa-admin/package.nix { }` | Package whose `share/inbuxa-admin` is served. |
| `domain` | `null` | Virtual host name. Required when `webServer` is `caddy` or `nginx`. |
| `webServer` | `"none"` | `caddy`, `nginx` or `none`. |
| `servedRoot` | (read-only) | The console's static files with substitutions applied. |
| `apiBaseUrl` | `""` | URL the browser uses for API calls. Empty keeps same-origin mode with `/api/*` proxied to `proxyBackend`. |
| `oauthClientId` | `""` | Value of the `oauth-client-id` meta tag. Empty keeps the app's own behavior. |
| `proxyBackend` | `"http://127.0.0.1:8080"` | Mail server address that `/api/*` is proxied to. Used only in same-origin mode. |
| `extraConfig` | `""` | Appended to the virtual host config. |
| `openFirewall` | `false` | Open ports 80 and 443. |

## Notes

- When this console is hosted (`webServer` caddy or nginx), `services.dev.inbuxa-server` and `services.dev.inbuxa-webmail` default their `adminUrl` to `https://<domain>` of this console.
- The package is the upstream `inbuxa-admin` build with a `nix-fixes` patch applied to its source.
