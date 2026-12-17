{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.shuffle;

  format = pkgs.formats.keyValue { };
  settingsFile = format.generate "shuffle-env" cfg.settings;

  backendURL = "127.0.0.1:${toString cfg.settings.BACKEND_PORT}";
in
{
  options.services.dev.shuffle = {
    enable = lib.mkEnableOption "the Shuffle SOAR platform";

    backendPackage = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/shuffle-backend/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/shuffle-backend/package.nix { }";
      description = "Shuffle backend package to run.";
    };

    frontendPackage = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/shuffle-frontend/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/shuffle-frontend/package.nix { }";
      description = "Shuffle frontend static build to serve.";
    };

    reverseProxy = lib.mkOption {
      type = lib.types.enum [
        "nginx"
        "caddy"
        "none"
      ];
      default = "nginx";
      description = ''
        Reverse proxy that serves the frontend and proxies `/api/v1` and `/api/v2`
        to the backend. `none` leaves the proxy to you (the backend listens on
        127.0.0.1:BACKEND_PORT and the frontend is at `frontendPackage`).
      '';
    };

    vhostName = lib.mkOption {
      type = lib.types.str;
      default = "shuffle-vhost";
      description = ''
        Virtual host name. With `nginx` this is only a name; with `caddy` it is the
        site address (for example `shuffle.example.com`), so set a real hostname.
      '';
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

    environmentFile = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.pathWith {
          inStore = false;
          absolute = true;
        }
      );
      default = null;
      example = "/run/secrets/shuffle.env";
      description = "Optional environment file for secrets (for example SHUFFLE_DEFAULT_APIKEY).";
    };

    settings = lib.mkOption {
      type = lib.types.submodule {
        freeformType = format.type;
        options = {
          BACKEND_PORT = lib.mkOption {
            type = lib.types.port;
            default = 5001;
            description = "Port the Shuffle backend listens on (proxied by nginx under /api/).";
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
    virtualisation.docker.enable = true;

    systemd.services.shuffle-backend = {
      description = "Shuffle backend";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network.target"
        "docker.service"
      ] ++ lib.optional cfg.opensearch.enable "opensearch.service";
      wants = [ "docker.service" ];
      startLimitIntervalSec = 60;
      startLimitBurst = 3;

      serviceConfig = {
        EnvironmentFile = lib.optional (cfg.environmentFile != null) cfg.environmentFile ++ [ settingsFile ];
        ExecStart = "${cfg.backendPackage}/bin/shuffle-backend";
        DynamicUser = true;
        SupplementaryGroups = [ "docker" ];
        LimitCORE = 0;
        KillSignal = "SIGINT";
        TimeoutStopSec = "30s";
        Restart = "on-failure";
      };
    };

    services.opensearch.enable = lib.mkDefault cfg.opensearch.enable;

    services.nginx = lib.mkIf (cfg.reverseProxy == "nginx") {
      enable = true;
      recommendedProxySettings = lib.mkDefault true;
      virtualHosts.${cfg.vhostName} = {
        root = "${cfg.frontendPackage}";
        locations = {
          "/" = {
            tryFiles = "$uri $uri/ /index.html";
          };
          "~ /api/v(1|2)" = {
            proxyPass = "http://${backendURL}";
            proxyWebsockets = true;
          };
        };
      };
    };

    services.caddy = lib.mkIf (cfg.reverseProxy == "caddy") {
      enable = true;
      virtualHosts.${cfg.vhostName}.extraConfig = ''
        root * ${cfg.frontendPackage}

        handle /api/v1/* {
          reverse_proxy ${backendURL}
        }

        handle /api/v2/* {
          reverse_proxy ${backendURL}
        }

        handle {
          try_files {path} /index.html
          file_server
        }
      '';
    };
  };
}
