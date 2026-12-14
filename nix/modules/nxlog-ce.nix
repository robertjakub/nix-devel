{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.nxlog-ce;

  absolutePath = lib.types.pathWith {
    inStore = false;
    absolute = true;
  };
in
{
  options.services.dev.nxlog-ce = {
    enable = lib.mkEnableOption "NXLog Community Edition";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/nxlog-ce/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/nxlog-ce/package.nix { }";
      description = "NXLog CE package to run.";
    };

    configFile = lib.mkOption {
      type = absolutePath;
      default = "/etc/nxlog/nxlog.conf";
      example = "/etc/nxlog/nxlog.conf";
      description = ''
        Path to the NXLog configuration file. The file is checked with
        `nxlog -v` before the service starts. It is not copied into the store,
        so it can contain secrets.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.nxlog-ce = {
      description = "NXLog Community Edition";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      restartTriggers = [ cfg.configFile ];

      serviceConfig = {
        # nxlog drops privileges itself based on its configuration, so the
        # unit runs as root and stays in the foreground for systemd.
        Type = "simple";
        ExecStartPre = "${cfg.package}/bin/nxlog -v -c ${cfg.configFile}";
        ExecStart = "${cfg.package}/bin/nxlog -f -c ${cfg.configFile}";
        ExecReload = "${cfg.package}/bin/nxlog -r";
        Restart = "on-failure";
        RestartSec = 5;
        # Runtime directories compiled into nxlog (see strings output for
        # /var/run/nxlog and /var/spool/nxlog).
        RuntimeDirectory = "nxlog";
        StateDirectory = "nxlog";
        LogsDirectory = "nxlog";
      };
    };
  };
}
