{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.shuffle-orborus;

  format = pkgs.formats.keyValue { };
  settingsFile = format.generate "shuffle-orborus-env" cfg.settings;
in
{
  options.services.dev.shuffle-orborus = {
    enable = lib.mkEnableOption "Shuffle Orborus, the container orchestrator for Shuffle workflows";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/shuffle-orborus/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/shuffle-orborus/package.nix { }";
      description = "Shuffle Orborus package to run.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.pathWith {
          inStore = false;
          absolute = true;
        }
      );
      default = null;
      example = "/run/secrets/shuffle-orborus.env";
      description = ''
        Optional environment file for secrets, for example AUTH (the runtime
        location auth key) and SHUFFLE_AUTHORIZATION.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          ENVIRONMENT_NAME = lib.mkOption {
            type = lib.types.str;
            default = "Shuffle";
            description = "Runtime location name (the queue Orborus polls).";
          };
          ORG = lib.mkOption {
            type = lib.types.str;
            default = "";
            description = "Shuffle organization ID.";
          };
          BASE_URL = lib.mkOption {
            type = lib.types.str;
            default = "http://127.0.0.1:5001";
            description = "Shuffle backend URL that Orborus polls for jobs (BASE_URL/api/v1/queue).";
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
      description = "Orborus environment settings, written to an environment file.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Orborus drives containers through the Docker socket.
    virtualisation.docker.enable = true;

    systemd.services.shuffle-orborus = {
      description = "Shuffle Orborus container orchestrator";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network.target"
        "docker.service"
      ];
      wants = [ "docker.service" ];
      startLimitIntervalSec = 60;
      startLimitBurst = 3;

      serviceConfig = {
        EnvironmentFile = lib.optional (cfg.environmentFile != null) cfg.environmentFile ++ [ settingsFile ];
        ExecStart = "${cfg.package}/bin/orborus";
        DynamicUser = true;
        SupplementaryGroups = [ "docker" ];
        LimitCORE = 0;
        KillSignal = "SIGINT";
        TimeoutStopSec = "30s";
        Restart = "on-failure";
      };
    };
  };
}
