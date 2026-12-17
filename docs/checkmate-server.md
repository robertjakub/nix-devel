# services.dev.checkmate-server

NixOS module for the Checkmate monitoring server (backend plus frontend behind a reverse proxy).

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.checkmate-server ];
}
```

## Examples

Local MongoDB, nginx in front (default):

```nix
{
  services.dev.checkmate-server = {
    enable = true;
    enableLocalDB = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
    vhostName = "checkmate.example.com";
  };
}
```

External MongoDB:

```nix
{
  services.dev.checkmate-server = {
    enable = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
    mongodbURIFile = "/run/secrets/checkmate-mongodb-uri";
    vhostName = "checkmate.example.com";
  };
}
```

Caddy instead of nginx (TLS handled by Caddy):

```nix
{
  services.dev.checkmate-server = {
    enable = true;
    reverseProxy = "caddy";
    enableLocalDB = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
    vhostName = "checkmate.example.com";
  };
}
```

Bring your own proxy:

```nix
{
  services.dev.checkmate-server = {
    enable = true;
    reverseProxy = "none";
    enableLocalDB = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
  };
}
```

With `none`, serve `${config.services.dev.checkmate-server.frontendPackage}` for the frontend, and proxy `/api/` and `/api-docs/` to `127.0.0.1:<settings.PORT>`.

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the service. |
| `backendPackage` | `pkgs.callPackage ../pkgs/checkmate-backend/package.nix { }` | Backend (Node) package to run. |
| `frontendPackage` | `pkgs.callPackage ../pkgs/checkmate-frontend/package.nix { }` | Static frontend package to serve. |
| `reverseProxy` | `"nginx"` | `nginx`, `caddy`, or `none`. |
| `vhostName` | `"checkmate-vhost"` | Virtual host name. With `caddy` it is the site address. |
| `enableLocalDB` | `false` | Run MongoDB on `127.0.0.1:27017`. |
| `jwtSecretFile` | required | JWT signing secret file (string path, not a Nix path). |
| `mongodbURIFile` | `null` | MongoDB connection string file. Required unless `enableLocalDB`. |
| `environmentFile` | `null` | Extra environment file loaded by the backend. |
| `settings.CLIENT_HOST` | `"http://127.0.0.1"` | Frontend host URI. |
| `settings.LOG_LEVEL` | `"info"` | `debug`, `info`, `warn`, or `error`. |
| `settings.ORIGIN` | `"localhost"` | CORS origin. |
| `settings.PORT` | `52345` | Backend port. |
| `settings.TOKEN_TTL` | `"1h"` | Token lifetime (vercel/ms format). |

Other `settings.*` keys are written to the environment file as-is.

## Notes

- Secrets are passed as files through systemd `LoadCredential`.
- The backend runs as a dynamic user.
- The backend and frontend are both built from upstream `bluewave-labs/Checkmate` tag `v4.2.1` (the `server` and `client` directories). Build them with `nix build .#checkmate-backend` and `nix build .#checkmate-frontend`.
- The frontend is built with `VITE_APP_API_BASE_URL=/api/v1`, so whatever serves it must proxy `/api/` on the same origin.
- The `checkmate-server` and `checkmate-server-caddy` VM tests need `NIXPKGS_ALLOW_UNFREE=1` (unfree `mongodb-ce`). They have not been run yet.
