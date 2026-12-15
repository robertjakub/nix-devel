{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.apfel;
in
{
  options.services.dev.apfel = {
    enable = lib.mkEnableOption "apfel OpenAI-compatible server for Apple Intelligence";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/apfel/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/apfel/package.nix { }";
      description = "apfel package to run.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the server binds to.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 11434;
      description = "Port the server listens on.";
    };

    extraArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "--token-auto" ];
      description = "Additional arguments passed to `apfel --serve`.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Runs as a per-user LaunchAgent, not a system daemon: Apple Intelligence
    # is only available inside the logged-in user's session.
    # launchd does not expand `~` or `$HOME` in StandardOutPath, so the command
    # runs through /bin/sh to append stdout and stderr to the per-user log.
    launchd.user.agents.apfel = {
      serviceConfig = {
        ProgramArguments = [
          "/bin/sh"
          "-c"
          ''exec ${lib.escapeShellArgs ([
            "${cfg.package}/bin/apfel"
            "--serve"
            "--host"
            cfg.host
            "--port"
            (toString cfg.port)
          ] ++ cfg.extraArgs)} >>"$HOME/Library/Logs/apfel.log" 2>&1''
        ];
        RunAtLoad = true;
        KeepAlive = true;
        ProcessType = "Interactive";
      };
    };
  };
}
