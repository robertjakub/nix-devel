{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.shuffle-orborus;

  format = pkgs.formats.keyValue { };

  # Each mode registers as its own runtime location, so it needs its own name,
  # auth key and container name. Shared settings (ORG, BASE_URL, ...) come first.
  envFileFor = mode: settingsFile: modeSettings:
    format.generate "shuffle-orborus-${mode}-env" (
      cfg.settings
      // { ENVIRONMENT_NAME = modeSettings.environmentName; }
      // { ORBORUS_CONTAINER_NAME = "shuffle-orborus-${mode}"; }
      // settingsFile
    );

  sensorSettings = lib.filterAttrs (_: v: v != null) {
    SHUFFLE_AGENT_SENSOR_MODE = "true";
    SHUFFLE_RESPONSE_ACTIONS = cfg.sensor.responseActions;
    SHUFFLE_SOFTWARE_LIST_ENABLED = lib.boolToString cfg.sensor.softwareList;
    SHUFFLE_HD_ENCRYPTED_CHECK = lib.boolToString cfg.sensor.hdEncryptedCheck;
    SHUFFLE_SCREENLOCK_CHECK = lib.boolToString cfg.sensor.screenlockCheck;
  };

  mkUnit = {
    description,
    mode,
    modeSettings,
    settingsFile,
    dynamicUser,
    engine ? null,
  }: {
    inherit description;
    wantedBy = [ "multi-user.target" ];
    after = [
      "network.target"
    ]
    ++ lib.optional (engine != null) engine.unit;
    wants = lib.optional (engine != null) engine.unit;
    startLimitIntervalSec = 60;
    startLimitBurst = 3;

    serviceConfig = {
      EnvironmentFile =
        lib.optional (modeSettings.environmentFile != null) modeSettings.environmentFile
        ++ [ (envFileFor mode settingsFile modeSettings) ];
      ExecStart = "${cfg.package}/bin/orborus";
      DynamicUser = dynamicUser;
      SupplementaryGroups = lib.optional (engine != null) engine.group;
      LimitCORE = 0;
      KillSignal = "SIGINT";
      TimeoutStopSec = "30s";
      Restart = "on-failure";
    };
  };

  modeOptions = description: {
    enable = lib.mkEnableOption description;

    environmentName = lib.mkOption {
      type = lib.types.str;
      description = ''
        Runtime location name this process registers as and polls. Must match a
        runtime location configured in Shuffle; it must differ between orchestrator
        and sensor.
      '';
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.pathWith {
          inStore = false;
          absolute = true;
        }
      );
      default = null;
      example = "/run/secrets/orborus-orchestrator.env";
      description = ''
        Environment file with secrets for this mode, for example AUTH (the auth
        key of its runtime location) and SHUFFLE_AUTHORIZATION.
      '';
    };
  };
in
{
  options.services.dev.shuffle-orborus = {
    enable = lib.mkEnableOption "Shuffle Orborus (orchestrator and/or sensor)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/shuffle-orborus/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/shuffle-orborus/package.nix { }";
      description = "Shuffle Orborus package to run.";
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          ORG = lib.mkOption {
            type = lib.types.str;
            default = "";
            description = "Shuffle organization ID, shared by both modes.";
          };
          BASE_URL = lib.mkOption {
            type = lib.types.str;
            default = "http://127.0.0.1:5001";
            description = "Shuffle backend URL that Orborus polls (BASE_URL/api/v1/...).";
          };
          SHUFFLE_SWARM_CONFIG = lib.mkOption {
            type = lib.types.str;
            default = "run";
            description = "Swarm mode setting passed to Orborus (upstream uses 'run').";
          };
          DOCKER_API_VERSION = lib.mkOption {
            type = lib.types.str;
            default = "1.44";
            description = "Docker API version Orborus uses when talking to the daemon.";
          };
        };
      };
      default = { };
      description = "Orborus settings shared by both modes, written to each mode's environment file.";
    };

    orchestrator = modeOptions "the orchestrator (runs Shuffle workflow containers through Docker)" // {
      environmentName = lib.mkOption {
        type = lib.types.str;
        default = "orchestrator";
        description = "Runtime location name for the orchestrator.";
      };

    };

    sensor = modeOptions "the sensor (endpoint monitoring and response on this host)" // {
      environmentName = lib.mkOption {
        type = lib.types.str;
        default = "sensor";
        description = "Runtime location (sensor group) name for the sensor.";
      };

      responseActions = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.enum [
            "controlled"
            "full"
          ]
        );
        default = null;
        description = ''
          Response actions the sensor may run. `full` also allows live debugging.
          Null disables response actions.
        '';
      };

      softwareList = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Report the installed software list.";
      };

      hdEncryptedCheck = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Report whether the disk is encrypted.";
      };

      screenlockCheck = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Report whether the screen lock is enabled.";
      };
    };
  };

  config = lib.mkIf cfg.enable (
    let
      dockerOn = config.virtualisation.docker.enable;
      podmanOn = config.virtualisation.podman.enable && config.virtualisation.podman.dockerSocket.enable;
      # Docker wins when both are enabled; podman is reached through its
      # Docker-compatible socket, which is group-owned by `podman`.
      engine =
        if dockerOn then { unit = "docker.service"; group = "docker"; }
        else { unit = "podman.socket"; group = "podman"; };
    in
    {
    assertions = [
      {
        assertion = cfg.orchestrator.enable || cfg.sensor.enable;
        message = "services.dev.shuffle-orborus: enable at least one of orchestrator or sensor.";
      }
      {
        assertion = !(cfg.orchestrator.enable && cfg.sensor.enable) || cfg.orchestrator.environmentName != cfg.sensor.environmentName;
        message = "services.dev.shuffle-orborus: orchestrator and sensor need different environmentName values.";
      }
      {
        assertion = !cfg.orchestrator.enable || dockerOn || podmanOn;
        message = "services.dev.shuffle-orborus: the orchestrator needs virtualisation.docker, or virtualisation.podman with dockerSocket.enable.";
      }
    ];

    # The orchestrator drives workflow containers through the Docker API, so the
    # host must provide Docker, or Podman with its Docker-compatible socket.
    # Sensor mode never creates a Docker client (orborus.go: the Docker client is
    # only built in the non-sensor branch), so it needs no engine.
    systemd.services.shuffle-orborus-orchestrator = lib.mkIf cfg.orchestrator.enable (mkUnit {
      description = "Shuffle Orborus orchestrator";
      mode = "orchestrator";
      modeSettings = cfg.orchestrator;
      settingsFile = { };
      dynamicUser = true;
      engine = engine;
    });

    systemd.services.shuffle-orborus-sensor = lib.mkIf cfg.sensor.enable (mkUnit {
      description = "Shuffle Orborus sensor";
      mode = "sensor";
      modeSettings = cfg.sensor;
      settingsFile = sensorSettings;
      # Disk encryption, screen lock, software list and response actions need
      # host access, so the sensor runs as root rather than a dynamic user.
      dynamicUser = false;
    });
    }
  );
}
