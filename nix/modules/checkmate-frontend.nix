{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.checkmate-frontend;
in
{
  options.services.dev.checkmate-frontend = {
    enable = lib.mkEnableOption "the Checkmate frontend (static files behind a reverse proxy)";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/checkmate-frontend/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/checkmate-frontend/package.nix { }";
      description = "Checkmate frontend package (static files) to serve.";
    };

    reverseProxy = lib.mkOption {
      type = lib.types.enum [
        "nginx"
        "caddy"
        "none"
      ];
      default = "nginx";
      description = ''
        Reverse proxy that serves the frontend and proxies `/api/` and `/api-docs/`
        to `backendURL`. `none` leaves the proxy to you.
      '';
    };

    vhostName = lib.mkOption {
      type = lib.types.str;
      default = "checkmate-vhost";
      description = ''
        Virtual host name. With `nginx` this is only a name; with `caddy` it is the
        site address (for example `checkmate.example.com`), so set a real hostname.
      '';
    };

    backendURL = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1:52345";
      example = "10.0.0.5:52345";
      description = ''
        Address of the Checkmate backend as `host:port`, without a scheme. The target
        for `/api/` and `/api-docs/`. Must match the backend's `settings.PORT`.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.nginx = lib.mkIf (cfg.reverseProxy == "nginx") {
      enable = true;
      recommendedProxySettings = lib.mkDefault true;
      virtualHosts.${cfg.vhostName} = {
        locations = {
          "/" = {
            root = "${cfg.package}";
            index = "index.html index.htm";
            tryFiles = "$uri $uri/ /index.html";
          };
          "/api/" = {
            proxyPass = "http://${cfg.backendURL}/api/";
            proxyWebsockets = true;
          };
          "/api-docs/" = {
            proxyPass = "http://${cfg.backendURL}/api-docs/";
            proxyWebsockets = true;
          };
        };
      };
    };

    services.caddy = lib.mkIf (cfg.reverseProxy == "caddy") {
      enable = true;
      virtualHosts.${cfg.vhostName}.extraConfig = ''
        root * ${cfg.package}

        handle /api/* {
          reverse_proxy ${cfg.backendURL}
        }

        handle /api-docs/* {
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
