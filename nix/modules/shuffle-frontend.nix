{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.shuffle-frontend;
in
{
  options.services.dev.shuffle-frontend = {
    enable = lib.mkEnableOption "the Shuffle frontend (static files behind a reverse proxy)";

    package = lib.mkOption {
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
        to `backendURL`. `none` leaves the proxy to you (the frontend is at `package`).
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

    backendURL = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1:5001";
      example = "10.0.0.5:5001";
      description = ''
        Address of the Shuffle backend as `host:port`, without a scheme. Use the
        backend host when it runs elsewhere. The port must match the backend's
        `settings.BACKEND_PORT`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.nginx = lib.mkIf (cfg.reverseProxy == "nginx") {
      enable = true;
      recommendedProxySettings = lib.mkDefault true;
      virtualHosts.${cfg.vhostName} = {
        root = "${cfg.package}";
        locations = {
          "/" = {
            tryFiles = "$uri $uri/ /index.html";
          };
          "~ /api/v(1|2)" = {
            proxyPass = "http://${cfg.backendURL}";
            proxyWebsockets = true;
          };
        };
      };
    };

    services.caddy = lib.mkIf (cfg.reverseProxy == "caddy") {
      enable = true;
      virtualHosts.${cfg.vhostName}.extraConfig = ''
        root * ${cfg.package}

        handle /api/v1/* {
          reverse_proxy ${cfg.backendURL}
        }

        handle /api/v2/* {
          reverse_proxy ${cfg.backendURL}
        }

        handle {
          try_files {path} /index.html
          file_server
        }
      '';
    };
  };
}
