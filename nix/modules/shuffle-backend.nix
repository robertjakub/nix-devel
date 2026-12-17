{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.shuffle-backend;

  format = pkgs.formats.keyValue { };
  settingsFile = format.generate "shuffle-backend-env" cfg.settings;
in
{
  options.services.dev.shuffle-backend = {
    enable = lib.mkEnableOption "the Shuffle backend (API server and workflow engine)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/shuffle-backend/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/shuffle-backend/package.nix { }";
      description = "Shuffle backend package to run.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.pathWith {
          inStore = false;
          absolute = true;
        }
      );
      default = null;
      example = "/run/secrets/shuffle-backend.env";
      description = "Optional environment file for secrets (for example SHUFFLE_DEFAULT_APIKEY).";
    };

    opensearch = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = ''
          Run a local OpenSearch instance. Shuffle requires OpenSearch
          (SHUFFLE_ELASTIC=true); set this to false to point at your own cluster
          through `settings`.
        '';
      };
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          BACKEND_PORT = lib.mkOption {
            type = lib.types.port;
            default = 5001;
            description = ''
              Port the Shuffle backend listens on, on all interfaces. A frontend on
              another host must use this port in its `backendURL`.
            '';
          };
          SHUFFLE_ELASTIC = lib.mkOption {
            type = lib.types.enum [
              "true"
              "false"
            ];
            default = "true";
            description = "Use OpenSearch as the datastore. Shuffle needs this set to true.";
          };
          ENVIRONMENT_NAME = lib.mkOption {
            type = lib.types.str;
            default = "Shuffle";
            description = "Environment name shown by the backend.";
          };
        };
      };
      default = { };
      description = "Backend environment settings, written to an environment file.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.shuffle-backend = {
      description = "Shuffle backend";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ] ++ lib.optional cfg.opensearch.enable "opensearch.service";
      startLimitIntervalSec = 60;
      startLimitBurst = 3;

      serviceConfig = {
        EnvironmentFile = lib.optional (cfg.environmentFile != null) cfg.environmentFile ++ [ settingsFile ];
        ExecStart = "${cfg.package}/bin/shuffle-backend";
        DynamicUser = true;
        LimitCORE = 0;
        KillSignal = "SIGINT";
        TimeoutStopSec = "30s";
        Restart = "on-failure";
      };
    };

    services.opensearch.enable = lib.mkDefault cfg.opensearch.enable;
  };
}
