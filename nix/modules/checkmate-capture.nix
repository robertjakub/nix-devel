{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.checkmate-capture;
in
{
  options.services.dev.checkmate-capture = {
    enable = lib.mkEnableOption "the Checkmate capture agent";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/checkmate-capture/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/checkmate-capture/package.nix { }";
      description = "Checkmate capture package to run.";
    };

    ginMode = lib.mkOption {
      type = lib.types.enum [
        "release"
        "debug"
      ];
      default = "release";
      description = "Mode of the Gin web framework.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 59232;
      description = "Port the capture agent listens on.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to open the capture agent port in the firewall.";
    };

    apiSecretFile = lib.mkOption {
      type = lib.types.pathWith {
        inStore = false;
        absolute = true;
      };
      description = "Path to a file containing the API secret key.";
    };
  };

  config = lib.mkIf cfg.enable {
    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];

    systemd.services.checkmate-capture = {
      description = "Checkmate capture agent";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      startLimitIntervalSec = 60;
      startLimitBurst = 3;

      environment = {
        GIN_MODE = cfg.ginMode;
        PORT = toString cfg.port;
      };

      serviceConfig = {
        LoadCredential = [ "API_SECRET:${cfg.apiSecretFile}" ];
        DynamicUser = true;
        LimitCORE = 0;
        KillSignal = "SIGINT";
        TimeoutStopSec = "30s";
        Restart = "on-failure";
      };

      script = ''
        set -eou pipefail
        shopt -s inherit_errexit

        API_SECRET="$(<"$CREDENTIALS_DIRECTORY/API_SECRET")" exec ${lib.getExe cfg.package}
      '';
    };
  };
}
