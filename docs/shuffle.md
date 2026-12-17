# services.dev.shuffle

NixOS module for the Shuffle SOAR platform (Go backend plus static frontend behind a reverse proxy, with a local OpenSearch by default).

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.shuffle ];
}
```

## Examples

Local OpenSearch, nginx in front (default):

```nix
{
  services.dev.shuffle = {
    enable = true;
    vhostName = "shuffle.example.com";
  };
}
```

Caddy instead of nginx (TLS handled by Caddy; `vhostName` is the site address):

```nix
{
  services.dev.shuffle = {
    enable = true;
    reverseProxy = "caddy";
    vhostName = "shuffle.example.com";
  };
}
```

Bring your own proxy:

```nix
{
  services.dev.shuffle = {
    enable = true;
    reverseProxy = "none";
  };
}
```

With `none`, serve `${config.services.dev.shuffle.frontendPackage}` for the frontend, and proxy `/api/v1` and `/api/v2` to `127.0.0.1:<settings.BACKEND_PORT>`.

External OpenSearch (no local instance; point the backend at your cluster through `settings`):

```nix
{
  services.dev.shuffle = {
    enable = true;
    opensearch.enable = false;
    vhostName = "shuffle.example.com";
    settings = {
      SHUFFLE_ELASTIC = "true";
      # Add the OpenSearch connection keys here. The exact key names are
      # not defined in this module; see the Notes section.
    };
  };
}
```

Secrets from a file (for example the default API key):

```nix
{
  services.dev.shuffle = {
    enable = true;
    vhostName = "shuffle.example.com";
    environmentFile = "/run/secrets/shuffle.env";
  };
}
```

`/run/secrets/shuffle.env` is a plain `KEY=value` file, for example `SHUFFLE_DEFAULT_APIKEY=...`.

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the Shuffle SOAR platform. |
| `backendPackage` | `pkgs.callPackage ../pkgs/shuffle-backend/package.nix { }` | Shuffle backend package to run (`bin/shuffle-backend`). |
| `frontendPackage` | `pkgs.callPackage ../pkgs/shuffle-frontend/package.nix { }` | Shuffle frontend static build to serve. |
| `reverseProxy` | `"nginx"` | `nginx`, `caddy`, or `none`. `none` leaves the proxy to you. |
| `vhostName` | `"shuffle-vhost"` | Virtual host name. With `nginx` it is only a name; with `caddy` it is the site address, so set a real hostname. |
| `opensearch.enable` | `true` | Run a local OpenSearch instance (`services.opensearch.enable`, set with `mkDefault`). Set to `false` to use an external cluster. |
| `environmentFile` | `null` | Absolute path (not in the Nix store) to an environment file loaded by the backend, for secrets such as `SHUFFLE_DEFAULT_APIKEY`. |
| `settings` | `{ }` | Backend environment settings, written to an environment file. Freeform: any `KEY = value` pair is accepted. |
| `settings.BACKEND_PORT` | `5001` | Port the backend listens on, on `127.0.0.1`. Must be a valid port number. |
| `settings.SHUFFLE_ELASTIC` | `"true"` | Use OpenSearch as the datastore. Accepts `"true"` or `"false"`; Shuffle needs `"true"`. |
| `settings.ENVIRONMENT_NAME` | `"Shuffle"` | Environment name shown by the backend. |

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

- `virtualisation.docker.enable` is set to `true` automatically.
- The `shuffle-backend` systemd service runs with `DynamicUser = true` and `SupplementaryGroups = [ "docker" ]`, so it can start Docker containers. It is ordered after `network.target`, `docker.service`, and `opensearch.service` (the last only when `opensearch.enable` is true). It restarts on failure, with a start limit of 3 per 60 seconds.
- Backend environment: the service loads `environmentFile` first (if set), then the file generated from `settings`. Because `settings` is loaded last, a key present in both is taken from `settings`.
- Routing (nginx and caddy): the frontend is served from the package root with SPA fallback to `/index.html`. `/api/v1` and `/api/v2` are proxied to `127.0.0.1:<settings.BACKEND_PORT>`. With nginx, the location is a regex (`~ /api/v(1|2)`) with websocket proxying enabled, and `recommendedProxySettings` is enabled by default.
- `settings.SHUFFLE_ELASTIC` must be `"true"`. The module's own description says Shuffle requires OpenSearch, so `opensearch.enable = false` only makes sense together with an external OpenSearch cluster reachable from the backend.
- Unclear from the module: the module has no option for the OpenSearch host, port, or credentials, and the nix files do not name the environment variables the backend reads for them. The external-OpenSearch example therefore only sets `SHUFFLE_ELASTIC`. Check the upstream backend configuration for the connection keys, then add them under `settings`.
- Unclear from the module: whether the backend also needs other `settings` keys beyond the three listed. The module accepts freeform keys, but the nix files do not document any others.
- The `shuffle-orborus` module (`services.dev.shuffle-orborus` in `nix/modules/shuffle-orborus.nix`) is a separate module and is not covered here.
