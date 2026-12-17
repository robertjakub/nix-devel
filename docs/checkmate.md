# Checkmate: services.dev.checkmate-backend and services.dev.checkmate-frontend

NixOS modules for the Checkmate monitoring server. The API backend and the static frontend are separate modules, so they can run on one host or on two.

- `services.dev.checkmate-backend`: the Node API server, with an optional local MongoDB.
- `services.dev.checkmate-frontend`: the static frontend behind nginx or caddy, which also proxies `/api/` and `/api-docs/` to the backend.

## Import

Backend host:

```nix
{
  imports = [ inputs.nix-devel.nixosModules.checkmate-backend ];
}
```

Frontend host:

```nix
{
  imports = [ inputs.nix-devel.nixosModules.checkmate-frontend ];
}
```

Both roles on one host: import both.

```nix
{
  imports = [
    inputs.nix-devel.nixosModules.checkmate-backend
    inputs.nix-devel.nixosModules.checkmate-frontend
  ];
}
```

## Examples

### Single host

Local MongoDB, nginx in front (default). The frontend's `backendURL` must match `settings.PORT`:

```nix
{
  services.dev.checkmate-backend = {
    enable = true;
    enableLocalDB = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
  };

  services.dev.checkmate-frontend = {
    enable = true;
    vhostName = "checkmate.example.com";
    backendURL = "127.0.0.1:52345";
  };
}
```

External MongoDB:

```nix
{
  services.dev.checkmate-backend = {
    enable = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
    mongodbURIFile = "/run/secrets/checkmate-mongodb-uri";
  };

  services.dev.checkmate-frontend = {
    enable = true;
    vhostName = "checkmate.example.com";
    backendURL = "127.0.0.1:52345";
  };
}
```

Caddy instead of nginx (TLS handled by Caddy):

```nix
{
  services.dev.checkmate-backend = {
    enable = true;
    enableLocalDB = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
  };

  services.dev.checkmate-frontend = {
    enable = true;
    reverseProxy = "caddy";
    vhostName = "checkmate.example.com";
    backendURL = "127.0.0.1:52345";
  };
}
```

Bring your own proxy. Serve `config.services.dev.checkmate-frontend.package` for the frontend, and proxy `/api/` and `/api-docs/` to `127.0.0.1:<settings.PORT>`:

```nix
{
  services.dev.checkmate-backend = {
    enable = true;
    enableLocalDB = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
  };

  services.dev.checkmate-frontend.enable = true;
  services.dev.checkmate-frontend.reverseProxy = "none";
}
```

### Separate hosts

Backend host (no proxy, no vhost). Set `CLIENT_HOST` to the frontend's address:

```nix
{
  services.dev.checkmate-backend = {
    enable = true;
    enableLocalDB = true;
    jwtSecretFile = "/run/secrets/checkmate-jwt";
    settings = {
      CLIENT_HOST = "https://checkmate.example.com";
      PORT = 52345;
    };
  };
}
```

Frontend host (static files and proxy, pointing at the backend host):

```nix
{
  services.dev.checkmate-frontend = {
    enable = true;
    vhostName = "checkmate.example.com";
    backendURL = "10.0.0.5:52345";   # host:port of the backend host, no scheme
  };
}
```

The frontend's `backendURL` port must match the backend's `settings.PORT`. Nothing checks this across hosts.

The backend port is open on all interfaces, and this module does not open the firewall for it. Allow the port only from the frontend host, using your firewall configuration. The frontend-to-backend hop is plain HTTP, so use a private network or a TLS tunnel for that link.

## Options

### `services.dev.checkmate-backend`

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the Checkmate backend. |
| `package` | `pkgs.callPackage ../pkgs/checkmate-backend/package.nix { }` | Backend (Node) package to run. |
| `enableLocalDB` | `false` | Run MongoDB on `127.0.0.1:27017`. |
| `jwtSecretFile` | required | JWT signing secret file (absolute path, not in the Nix store). |
| `mongodbURIFile` | `null` | MongoDB connection string file. Required unless `enableLocalDB`. |
| `environmentFile` | `null` | Extra environment file loaded by the backend. |
| `settings.CLIENT_HOST` | `"http://127.0.0.1"` | Frontend URI as the backend knows it. With the frontend on another host, set it to the frontend's address. |
| `settings.LOG_LEVEL` | `"info"` | `debug`, `info`, `warn`, or `error`. |
| `settings.ORIGIN` | `"localhost"` | CORS origin. |
| `settings.PORT` | `52345` | Backend port, on all interfaces. |
| `settings.TOKEN_TTL` | `"1h"` | Token lifetime (vercel/ms format). |

Other `settings.*` keys are written to the environment file as-is.

### `services.dev.checkmate-frontend`

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the Checkmate frontend. |
| `package` | `pkgs.callPackage ../pkgs/checkmate-frontend/package.nix { }` | Static frontend package to serve. |
| `reverseProxy` | `"nginx"` | `nginx`, `caddy`, or `none`. `none` leaves the proxy to you. |
| `vhostName` | `"checkmate-vhost"` | Virtual host name. With `caddy` it is the site address, so set a real hostname. |
| `backendURL` | `"127.0.0.1:52345"` | Backend address as `host:port`, without a scheme. The target for `/api/` and `/api-docs/`. Must match the backend's `settings.PORT`. |

## Notes

- Secrets are passed as files through systemd `LoadCredential`.
- The backend runs as a dynamic user.
- The backend and frontend are both built from upstream `bluewave-labs/Checkmate` tag `v4.2.1` (the `server` and `client` directories). Build them with `nix build .#checkmate-backend` and `nix build .#checkmate-frontend`.
- The frontend is built with `VITE_APP_API_BASE_URL=/api/v1`, so whatever serves it must proxy `/api/` on the same origin. Behind the proxy, the browser makes same-origin requests.
- The VM tests `checkmate-single-host` and `checkmate-single-host-caddy` (in `nix/tests/`) need `NIXPKGS_ALLOW_UNFREE=1` (unfree `mongodb-ce`). They configure the two roles on one host and have not been run since the split.
- The backend's origin and CORS checks against `CLIENT_HOST` and `ORIGIN` have not been tested with the frontend on another host.
