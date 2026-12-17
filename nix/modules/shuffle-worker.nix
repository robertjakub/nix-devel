{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.shuffle-worker;

  format = pkgs.formats.keyValue { };
  settingsFile = format.generate "shuffle-worker-env" cfg.settings;
in
{
  options.services.dev.shuffle-worker = {
    enable = lib.mkEnableOption "the Shuffle worker (runs workflow app containers)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/shuffle-worker/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/shuffle-worker/package.nix { }";
      description = "Shuffle worker package to run.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.pathWith {
          inStore = false;
          absolute = true;
        }
      );
      default = null;
      example = "/run/secrets/shuffle-worker.env";
      description = "Optional environment file for secrets (for example AUTHORIZATION).";
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          ENVIRONMENT_NAME = lib.mkOption {
            type = lib.types.str;
            default = "Shuffle";
            description = "Environment name the worker reports to the backend.";
          };
          SHUFFLE_SWARM_CONFIG = lib.mkOption {
            type = lib.types.enum [
              "run"
              "swarm"
              "off"
            ];
            default = "run";
            description = ''
              Long-running worker mode. `run` and `swarm` skip per-execution
              cleanup so the worker stays up for several executions.
            '';
          };
        };
      };
      default = { };
      description = "Worker environment settings, written to an environment file.";
    };
  };

  config = lib.mkIf cfg.enable {
    # The worker drives app containers through the Docker API.
    virtualisation.docker.enable = true;

    systemd.services.shuffle-worker = {
      description = "Shuffle worker";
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
        ExecStart = "${cfg.package}/bin/shuffle-worker";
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
