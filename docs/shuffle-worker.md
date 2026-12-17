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

- `virtualisation.docker.enable` is set automatically. The worker deploys app containers through the Docker API.
- The systemd unit `shuffle-worker` runs as a dynamic user in the `docker` group. It restarts on failure and is rate-limited to 3 starts per 60 seconds.
- Secrets go in `environmentFile`. Generated settings are written to the Nix store and are readable by any local user.
- The package wraps the binary so the Docker CLI is on its `PATH`.
- Upstream source is `Shuffle/Shuffle` at `v2.2.0`, built from `functions/onprem/worker`. The package ships a tidied `go.sum` because the upstream one is stale.
- The package is `platforms = lib.platforms.unix`.
