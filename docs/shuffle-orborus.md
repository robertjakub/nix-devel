# services.dev.shuffle-orborus

NixOS module for Shuffle Orborus, the runner that connects a host to a Shuffle backend. It can run the orchestrator mode, the sensor mode, or both on one host. Each mode is a separate systemd unit.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.shuffle-orborus ];
}
```

## Examples

Orchestrator only:

```nix
{
  services.dev.shuffle-orborus = {
    enable = true;
    settings.ORG = "my-org-id";
    settings.BASE_URL = "https://shuffle.example.com";
    orchestrator.enable = true;
  };
}
```

Sensor only (runs as root):

```nix
{
  services.dev.shuffle-orborus = {
    enable = true;
    settings.ORG = "my-org-id";
    settings.BASE_URL = "https://shuffle.example.com";
    sensor = {
      enable = true;
      responseActions = "controlled";
    };
  };
}
```

Both modes on one host. Each mode needs its own `environmentName`, and the two must differ (asserted):

```nix
{
  services.dev.shuffle-orborus = {
    enable = true;
    settings.ORG = "my-org-id";
    settings.BASE_URL = "https://shuffle.example.com";

    orchestrator = {
      enable = true;
      environmentName = "orchestrator";
    };

    sensor = {
      enable = true;
      environmentName = "sensor";
      responseActions = "controlled";
    };
  };
}
```

With secrets in `environmentFile`. The file path is a runtime path outside the Nix store (for example one provided by sops-nix or agenix). Put only secrets there, such as the auth key of the runtime location and `SHUFFLE_AUTHORIZATION`:

```nix
{
  services.dev.shuffle-orborus = {
    enable = true;
    settings.ORG = "my-org-id";
    settings.BASE_URL = "https://shuffle.example.com";

    orchestrator = {
      enable = true;
      environmentFile = "/run/secrets/orborus-orchestrator.env";
    };

    sensor = {
      enable = true;
      environmentFile = "/run/secrets/orborus-sensor.env";
      responseActions = "controlled";
    };
  };
}
```

## Options

### Top level

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the module. Requires at least one of `orchestrator.enable` or `sensor.enable`. |
| `package` | `pkgs.callPackage ../pkgs/shuffle-orborus/package.nix { }` | Shuffle Orborus package to run. Its `bin/orborus` is the `ExecStart` of both units. |

### `settings.*`

Shared by both modes. Written to each mode's generated environment file. Any extra key is accepted (freeform) and written as well.

| Option | Default | Description |
| --- | --- | --- |
| `settings.ORG` | `""` | Shuffle organization ID, shared by both modes. Empty by default, so set it. |
| `settings.BASE_URL` | `"http://127.0.0.1:5001"` | Shuffle backend URL that Orborus polls (`BASE_URL/api/v1/...`). |
| `settings.SHUFFLE_SWARM_CONFIG` | `"run"` | Swarm mode setting passed to Orborus (upstream uses `run`). |
| `settings.DOCKER_API_VERSION` | `"1.44"` | Docker API version Orborus uses when talking to the daemon. |

### `orchestrator.*`

Enables the orchestrator unit `shuffle-orborus-orchestrator`, which runs Shuffle workflow containers through Docker.

| Option | Default | Description |
| --- | --- | --- |
| `orchestrator.enable` | `false` | Run the orchestrator. |
| `orchestrator.environmentName` | `"orchestrator"` | Runtime location name this process registers as and polls. Must match a runtime location configured in Shuffle, and must differ from the sensor's name. |
| `orchestrator.environmentFile` | `null` | Absolute path to a secrets environment file for this mode, for example `AUTH` (the auth key of its runtime location) and `SHUFFLE_AUTHORIZATION`. Not read from the Nix store. |

### `sensor.*`

Enables the sensor unit `shuffle-orborus-sensor`, which provides endpoint monitoring and response on this host. It runs as root.

| Option | Default | Description |
| --- | --- | --- |
| `sensor.enable` | `false` | Run the sensor. |
| `sensor.environmentName` | `"sensor"` | Runtime location (sensor group) name for the sensor. Must differ from the orchestrator's name. |
| `sensor.environmentFile` | `null` | Absolute path to a secrets environment file for this mode, for example `AUTH` and `SHUFFLE_AUTHORIZATION`. Not read from the Nix store. |
| `sensor.responseActions` | `null` | Response actions the sensor may run: `"controlled"` or `"full"` (`full` also allows live debugging). `null` disables response actions. Written as `SHUFFLE_RESPONSE_ACTIONS` only when set. |
| `sensor.softwareList` | `true` | Report the installed software list (`SHUFFLE_SOFTWARE_LIST_ENABLED`). |
| `sensor.hdEncryptedCheck` | `true` | Report whether the disk is encrypted (`SHUFFLE_HD_ENCRYPTED_CHECK`). |
| `sensor.screenlockCheck` | `true` | Report whether the screen lock is enabled (`SHUFFLE_SCREENLOCK_CHECK`). |

The sensor's flags are written as the strings `"true"` or `"false"`.

## Package

`nix/pkgs/shuffle-orborus/package.nix` builds the `orborus` binary from the upstream Go project with `buildGoModule`.

- Upstream: <https://github.com/Shuffle/orborus> (`meta.homepage`)
- Source: pinned to a commit of `Shuffle/orborus` (version `unstable-2026-12-17`)
- License: AGPL-3.0-only (`lib.licenses.agpl3Only`)
- Platforms: all Unix systems (`lib.platforms.unix`)
- Main program: `orborus`
- `doCheck = false`: the package file states that upstream ships no tests that run without a live Docker daemon or Shuffle backend.
- CGO: the package deliberately does not force `CGO_ENABLED=0`. The file's comment says the `osctrl` darwin code uses cgo (`import "C"`) and is the only file providing `isolateHost`, `remoteControlBatch` and `Screenshot` on darwin.

Build it directly with:

```sh
nix build .#shuffle-orborus
```

## Notes

- Each mode's environment file is generated in the Nix store with `pkgs.formats.keyValue`. It contains `settings.*`, `ENVIRONMENT_NAME` (from `environmentName`), `ORBORUS_CONTAINER_NAME` (`shuffle-orborus-orchestrator` or `shuffle-orborus-sensor`) and, for the sensor, the sensor flags. The file is written in key=value form.
- Generated files live in `/nix/store` and are readable by any local user. Put only secrets in `environmentFile`. Do not put secrets in `settings`.
- `environmentFile` is loaded first and the generated file last, so for a duplicate key the generated value wins. `ENVIRONMENT_NAME` and `ORBORUS_CONTAINER_NAME` are always set by the module.
- The module does not enable a container engine. When the orchestrator is enabled, the host must provide Docker (`virtualisation.docker.enable = true`) or Podman with `virtualisation.podman.dockerSocket.enable = true`; an assertion enforces this. Docker is used when both are enabled.
- The orchestrator unit orders after and wants `docker.service` (or `podman.socket`), and joins the `docker` group (or `podman`). The sensor never uses an engine, so its unit has no engine ordering and no engine group.
- Orchestrator runs as a `DynamicUser`. Sensor runs as root (`DynamicUser = false`, no `User` set), because disk encryption, screen lock, software list and response action checks need host access.
- Both units use `Restart = "on-failure"`, `startLimitBurst = 3` within `startLimitIntervalSec = 60`, `KillSignal = "SIGINT"` and `TimeoutStopSec = "30s"`.
- The exact auth variable names (`AUTH`, `SHUFFLE_AUTHORIZATION`) come from the module's option descriptions. The module does not otherwise validate them.
- Not verified here: whether the sensor's `responseActions` values or the upstream `SHUFFLE_SWARM_CONFIG = "run"` default match the current upstream release at the pinned commit.
