# services.dev.shuffle-worker

NixOS module for the Shuffle worker, which runs workflow app containers for Shuffle executions through the Docker API.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.shuffle-worker ];
}
```

## Examples

Worker with defaults:

```nix
{
  services.dev.shuffle-worker.enable = true;
}
```

Worker with a secret loaded from a file:

```nix
{
  services.dev.shuffle-worker = {
    enable = true;
    environmentFile = "/run/secrets/shuffle-worker.env";
    settings.ENVIRONMENT_NAME = "Shuffle";
  };
}
```

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the Shuffle worker. |
| `package` | `pkgs.callPackage ../pkgs/shuffle-worker/package.nix { }` | Worker package to run. |
| `environmentFile` | `null` | Optional environment file for secrets, for example `AUTHORIZATION`. Must be an absolute, non-store path. |
| `settings.ENVIRONMENT_NAME` | `"Shuffle"` | Environment name the worker reports to the backend. |
| `settings.SHUFFLE_SWARM_CONFIG` | `"run"` | Long-running worker mode: `run`, `swarm`, or `off`. `run` and `swarm` skip per-execution cleanup so the worker stays up for several executions. |

Other `settings.*` keys are written to the environment file as-is.

## Notes

- The module does not enable a container engine. The host must enable one, and the module asserts it: either `virtualisation.docker.enable = true`, or `virtualisation.podman` with `dockerSocket.enable = true`. Docker is used when both are enabled.
- The unit orders after and wants `docker.service` (or `podman.socket` for podman), and runs as a dynamic user in the `docker` group (or `podman` for podman).
- Podman: the socket is group-owned by `podman`, so the worker reaches it through the Docker-compatible API. `dockerCompat` is optional.
- The systemd unit `shuffle-worker` restarts on failure and is rate-limited to 3 starts per 60 seconds.
- Secrets go in `environmentFile`. Generated settings are written to the Nix store and are readable by any local user.
- The package wraps the binary so the Docker CLI is on its `PATH`.
- Upstream source is `Shuffle/Shuffle` at `v2.2.0`, built from `functions/onprem/worker`. The package ships a tidied `go.sum` because the upstream one is stale.
- The package is `platforms = lib.platforms.unix`.
