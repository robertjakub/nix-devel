{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.traefik-proxy-admin;

  format = pkgs.formats.keyValue { };
  settingsFile = format.generate "traefik-proxy-admin-env" cfg.settings;

  absolutePath = lib.types.pathWith {
    inStore = false;
    absolute = true;
  };
in
{
  options.services.dev.traefik-proxy-admin = {
    enable = lib.mkEnableOption "Traefik Proxy Admin";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/traefik-proxy-admin/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/traefik-proxy-admin/package.nix { }";
      description = "Traefik Proxy Admin package to run.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "traefik-proxy-admin";
      description = "User account the service runs as.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr absolutePath;
      default = null;
      example = "/run/secrets/traefik-proxy-admin.env";
      description = "Optional environment file loaded by the service.";
    };

    databaseURIFile = lib.mkOption {
      type = absolutePath;
      description = "Path to a file containing the PostgreSQL connection URI.";
    };

    adminAuthSecretFile = lib.mkOption {
      type = absolutePath;
      description = ''
        Path to a file containing the admin auth secret.
        Generate one with `openssl rand -base64 48`.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          PORT = lib.mkOption {
            type = lib.types.port;
            default = 4321;
            description = "Port the service listens on.";
          };
          HOSTNAME = lib.mkOption {
            type = lib.types.str;
            default = "0.0.0.0";
            description = "Address the service listens on.";
          };
          ADMIN_AUTH_PROVIDER = lib.mkOption {
            type = lib.types.enum [
              "local"
              "sso"
            ];
            default = "local";
            description = "Admin authentication provider.";
          };
          ADMIN_COOKIE_SECURE = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Whether the admin session cookie is marked Secure.";
          };
        };
      };
      default = { };
      description = "Environment variables for the service, written to an environment file.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users = lib.mkIf (cfg.user == "traefik-proxy-admin") {
      traefik-proxy-admin = {
        isSystemUser = true;
        group = "traefik-proxy-admin";
        description = "Traefik Proxy Admin service user";
        extraGroups = [ "systemd-journal" ];
      };
    };
    users.groups = lib.mkIf (cfg.user == "traefik-proxy-admin") { traefik-proxy-admin = { }; };

    systemd.services.traefik-proxy-admin = {
      description = "Traefik Proxy Admin";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      environment.NEXT_TELEMETRY_DISABLED = "1";
      startLimitIntervalSec = 60;
      startLimitBurst = 3;

      serviceConfig = {
        User = cfg.user;
        EnvironmentFile = lib.optional (cfg.environmentFile != null) cfg.environmentFile ++ [ settingsFile ];
        LoadCredential = [
          "DB_URI:${cfg.databaseURIFile}"
          "ADMIN_SECRET:${cfg.adminAuthSecretFile}"
        ];
        StateDirectory = "traefik-proxy-admin";
        Restart = "on-failure";
      };

      script = ''
        set -eou pipefail
        shopt -s inherit_errexit

        cd ${cfg.package}
        ADMIN_AUTH_SECRET="$(<"$CREDENTIALS_DIRECTORY/ADMIN_SECRET")" \
        DATABASE_URL="$(<"$CREDENTIALS_DIRECTORY/DB_URI")" \
        exec ${cfg.package}/startserver ${cfg.package}/server.js
      '';
    };
  };
}
