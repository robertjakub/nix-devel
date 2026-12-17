{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.checkmate-backend;

  format = pkgs.formats.keyValue { };
  settingsFile = format.generate "checkmate-backend-env" cfg.settings;

  localMongodbURI = pkgs.writeText "checkmate-mongodb-uri" "mongodb://127.0.0.1:27017/uptime_db";
  mongodbURIFile = if cfg.enableLocalDB then localMongodbURI else cfg.mongodbURIFile;
in
{
  options.services.dev.checkmate-backend = {
    enable = lib.mkEnableOption "the Checkmate backend (API server)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/checkmate-backend/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/checkmate-backend/package.nix { }";
      description = "Checkmate backend (Node) package to run.";
    };

    enableLocalDB = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to run a local MongoDB instance for Checkmate.";
    };

    jwtSecretFile = lib.mkOption {
      type = lib.types.pathWith {
        inStore = false;
        absolute = true;
      };
      description = "Path to a file containing the secret used to sign JSON Web Tokens.";
    };

    mongodbURIFile = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.pathWith {
          inStore = false;
          absolute = true;
        }
      );
      default = null;
      description = ''
        Path to a file containing the MongoDB connection string.
        Required unless `enableLocalDB` is set.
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
      example = "/run/secrets/checkmate-backend.env";
      description = "Optional environment file loaded by the backend service.";
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          CLIENT_HOST = lib.mkOption {
            type = lib.types.str;
            default = "http://127.0.0.1";
            description = ''
              Frontend URI as the backend knows it. With the frontend on another host,
              set this to the frontend's address.
            '';
          };
          LOG_LEVEL = lib.mkOption {
            type = lib.types.enum [
              "debug"
              "info"
              "warn"
              "error"
            ];
            default = "info";
            description = "Log level.";
          };
          ORIGIN = lib.mkOption {
            type = lib.types.str;
            default = "localhost";
            description = "Origin requests to the server come from, for CORS.";
          };
          PORT = lib.mkOption {
            type = lib.types.port;
            default = 52345;
            description = "Port the Checkmate backend listens on, on all interfaces.";
          };
          TOKEN_TTL = lib.mkOption {
            type = lib.types.str;
            default = "1h";
            description = "Token lifetime in vercel/ms format (https://github.com/vercel/ms).";
          };
        };
      };
      default = { };
      description = "Backend settings, written to an environment file.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.enableLocalDB || cfg.mongodbURIFile != null;
        message = "services.dev.checkmate-backend: set mongodbURIFile or enable enableLocalDB.";
      }
    ];

    services.mongodb.enable = lib.mkDefault cfg.enableLocalDB;

    systemd.services.checkmate-backend = {
      description = "Checkmate backend";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ] ++ lib.optional cfg.enableLocalDB "mongodb.service";
      startLimitIntervalSec = 60;
      startLimitBurst = 3;

      serviceConfig = {
        EnvironmentFile = lib.optional (cfg.environmentFile != null) cfg.environmentFile ++ [ settingsFile ];
        LoadCredential = [
          "JWT_SECRET:${cfg.jwtSecretFile}"
          "MONGO_DB:${mongodbURIFile}"
        ];
        DynamicUser = true;
        PrivateDevices = true;
        LimitCORE = 0;
        KillSignal = "SIGINT";
        TimeoutStopSec = "30s";
        Restart = "on-failure";
      };

      script = ''
        set -eou pipefail
        shopt -s inherit_errexit

        DB_CONNECTION_STRING="$(<"$CREDENTIALS_DIRECTORY/MONGO_DB")" \
        JWT_SECRET="$(<"$CREDENTIALS_DIRECTORY/JWT_SECRET")" \
        ${cfg.package}/bin/checkmate-backend ${cfg.package}/backend/index.js
      '';
    };
  };
}
