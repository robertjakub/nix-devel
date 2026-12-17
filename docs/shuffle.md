# Shuffle: services.dev.shuffle-backend and services.dev.shuffle-frontend

NixOS modules for the Shuffle SOAR platform. The Go backend and the static frontend are separate modules, so they can run on one host or on two.

- `services.dev.shuffle-backend`: the API server and workflow engine, with an optional local OpenSearch.
- `services.dev.shuffle-frontend`: the static frontend behind nginx or caddy, which also proxies `/api/v1` and `/api/v2` to the backend.

## Import

Import the role each host runs.

Backend host:

```nix
{
  imports = [ inputs.nix-devel.nixosModules.shuffle-backend ];
}
```

Frontend host:

```nix
{
  imports = [ inputs.nix-devel.nixosModules.shuffle-frontend ];
}
```

Both roles on one host: import both.

```nix
{
  imports = [
    inputs.nix-devel.nixosModules.shuffle-backend
    inputs.nix-devel.nixosModules.shuffle-frontend
  ];
}
```

## Examples

### Single host

Both roles on one host, with a local OpenSearch and nginx in front (defaults). The frontend's `backendURL` must match `settings.BACKEND_PORT`:

```nix
{
  services.dev.shuffle-backend.enable = true;

  services.dev.shuffle-frontend = {
    enable = true;
    vhostName = "shuffle.example.com";
    backendURL = "127.0.0.1:5001";
  };
}
```

Caddy instead of nginx (TLS handled by Caddy; `vhostName` is the site address):

```nix
{
  services.dev.shuffle-backend.enable = true;

  services.dev.shuffle-frontend = {
    enable = true;
    reverseProxy = "caddy";
    vhostName = "shuffle.example.com";
    backendURL = "127.0.0.1:5001";
  };
}
```

Bring your own proxy. Serve `config.services.dev.shuffle-frontend.package` for the frontend, and proxy `/api/v1` and `/api/v2` to `127.0.0.1:<settings.BACKEND_PORT>`:

```nix
{
  services.dev.shuffle-backend.enable = true;

  services.dev.shuffle-frontend = {
    enable = true;
    reverseProxy = "none";
  };
}
```

External OpenSearch (no local instance; point the backend at your cluster through `settings`):

```nix
{
  services.dev.shuffle-backend = {
    enable = true;
    opensearch.enable = false;
    settings = {
      SHUFFLE_ELASTIC = "true";
      # Add the OpenSearch connection keys here. The exact key names are
      # not defined in this module; see the Notes section.
    };
  };

  services.dev.shuffle-frontend = {
    enable = true;
    vhostName = "shuffle.example.com";
    backendURL = "127.0.0.1:5001";
  };
}
```

Secrets from a file (for example the default API key) go on the backend:

```nix
{
  services.dev.shuffle-backend = {
    enable = true;
    environmentFile = "/run/secrets/shuffle-backend.env";
  };
}
```

`/run/secrets/shuffle-backend.env` is a plain `KEY=value` file, for example `SHUFFLE_DEFAULT_APIKEY=...`.

### Separate hosts

Backend host (no proxy, no vhost):

```nix
{
  services.dev.shuffle-backend = {
    enable = true;
    settings.BACKEND_PORT = 5001;
    # opensearch.enable = true;   # default: local OpenSearch
  };
}
```

Frontend host (static files and proxy, pointing at the backend host):

```nix
{
  services.dev.shuffle-frontend = {
    enable = true;
    vhostName = "shuffle.example.com";
    backendURL = "10.0.0.5:5001";   # host:port of the backend host, no scheme
  };
}
```

The frontend's `backendURL` port must match the backend's `settings.BACKEND_PORT`. Nothing checks this across hosts.

The backend port is open on all interfaces, and this module does not open the firewall for it. Allow `BACKEND_PORT` only from the frontend host, using your firewall configuration. The frontend-to-backend hop is plain HTTP, so use a private network or a TLS tunnel for that link.

## Options

### `services.dev.shuffle-backend`

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the Shuffle backend. |
| `package` | `pkgs.callPackage ../pkgs/shuffle-backend/package.nix { }` | Shuffle backend package to run (`bin/shuffle-backend`). |
| `environmentFile` | `null` | Absolute path (not in the Nix store) to an environment file loaded by the backend, for secrets such as `SHUFFLE_DEFAULT_APIKEY`. |
| `opensearch.enable` | `true` | Run a local OpenSearch instance (`services.opensearch.enable`, set with `mkDefault`). Set to `false` to use an external cluster. |
| `settings` | `{ }` | Backend environment settings, written to an environment file. Freeform: any `KEY = value` pair is accepted. |
| `settings.BACKEND_PORT` | `5001` | Port the backend listens on, on all interfaces. A frontend on another host must use this port in its `backendURL`. |
| `settings.SHUFFLE_ELASTIC` | `"true"` | Use OpenSearch as the datastore. Accepts `"true"` or `"false"`; Shuffle needs `"true"`. |
| `settings.ENVIRONMENT_NAME` | `"Shuffle"` | Environment name shown by the backend. |

### `services.dev.shuffle-frontend`

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the Shuffle frontend. |
| `package` | `pkgs.callPackage ../pkgs/shuffle-frontend/package.nix { }` | Shuffle frontend static build to serve. |
| `reverseProxy` | `"nginx"` | `nginx`, `caddy`, or `none`. `none` leaves the proxy to you. |
| `vhostName` | `"shuffle-vhost"` | Virtual host name. With `nginx` it is only a name; with `caddy` it is the site address, so set a real hostname. |
| `backendURL` | `"127.0.0.1:5001"` | Backend address as `host:port`, without a scheme. The target for `/api/v1` and `/api/v2`. Must match the backend's `settings.BACKEND_PORT`. |

## Packages

Both packages are built from the same upstream source, `Shuffle/Shuffle`, pinned to rev `9d11d6940e2507319a1340e5281e85ee25382bdb` and version `2.2.0`. Both declare `lib.platforms.unix` and the `agpl3Only` license, and both set `homepage = "https://shuffler.io"`.

- **`shuffle-backend`** (`nix/pkgs/shuffle-backend/package.nix`): the Go API server and workflow engine, built with `buildGoModule` from `backend/go-app`. Notable points:
  - The upstream `go.sum` is stale. The package copies a tidied `go.sum` from the package directory over it during `postPatch`.
  - It builds with `CGO_ENABLED = 0`.
  - At install time it copies `backend/app_gen` and a pinned `app_base.py` from the upstream `Shuffle/app_sdk` repository into `$out/share/shuffle`. The binary is renamed to `shuffle-backend`.
  - The wrapper `cd`s into `$out/share/shuffle/run` before starting, because the backend resolves `../app_gen` relative to its working directory, and puts `docker-client` on `PATH`.
  - Changelog: `https://github.com/Shuffle/Shuffle/releases`.
- **`shuffle-frontend`** (`nix/pkgs/shuffle-frontend/package.nix`): the static web build, built with `buildNpmPackage` from the upstream `frontend` directory. Notable points:
  - The upstream `package-lock.json` pins `@shuffleio/shuffle-core` 0.0.42 while `package.json` requires `^0.0.60`, so the package ships a regenerated lockfile.
  - It installs with `--legacy-peer-deps`, matching upstream.
  - The output is the contents of `build/`, copied to `$out`.

## Notes

- Neither module enables Docker. `virtualisation.docker` is not set by these modules.
- The `shuffle-backend` systemd service runs with `DynamicUser = true` and no `docker` group. It is ordered after `network.target` and `opensearch.service` (the last only when `opensearch.enable` is true). It restarts on failure, with a start limit of 3 per 60 seconds.
- The backend listens on all interfaces (`:<BACKEND_PORT>`), so it is reachable from other hosts unless the firewall blocks it. Restrict the port to the frontend host.
- Backend environment: the service loads `environmentFile` first (if set), then the file generated from `settings`. Because `settings` is loaded last, a key present in both is taken from `settings`.
- The reverse proxy belongs to the frontend role only. The backend host creates no proxy or vhost.
- Routing (nginx and caddy): the frontend is served from the package root with SPA fallback to `/index.html`. `/api/v1` and `/api/v2` are proxied to `backendURL`. With nginx, the location is a regex (`~ /api/v(1|2)`) with websocket proxying enabled, and `recommendedProxySettings` is enabled by default.
- The frontend calls the API on its own origin (`globalUrl = window.location.origin` in `frontend/src/App.jsx`). Behind the proxy, the browser makes same-origin requests and CORS does not apply to them. Separate-host cookie and origin checks are not tested.
- `settings.SHUFFLE_ELASTIC` must be `"true"`. The module's own description says Shuffle requires OpenSearch, so `opensearch.enable = false` only makes sense together with an external OpenSearch cluster reachable from the backend.
- Unclear from the module: the module has no option for the OpenSearch host, port, or credentials, and the nix files do not name the environment variables the backend reads for them. The external-OpenSearch example therefore only sets `SHUFFLE_ELASTIC`. Check the upstream backend configuration for the connection keys, then add them under `settings`.
- Unclear from the module: whether the backend also needs other `settings` keys beyond the three listed. The module accepts freeform keys, but the nix files do not document any others.
- Orborus, which connects to the backend through `BASE_URL`, is a separate module (`services.dev.shuffle-orborus`, see [shuffle-orborus.md](shuffle-orborus.md)). On a split setup its `BASE_URL` must point at the backend host.
