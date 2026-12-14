{ config, lib, pkgs, ... }:
let
  cfg = config.services.dev.passcore;

  absolutePath = lib.types.pathWith {
    inStore = false;
    absolute = true;
  };
in
{
  options.services.dev.passcore = {
    enable = lib.mkEnableOption "PassCore, a self-service password change utility for Active Directory";

    openFirewall = lib.mkEnableOption "opening the PassCore server port in the firewall";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ../pkgs/passcore/package.nix { };
      defaultText = lib.literalExpression "pkgs.callPackage ../pkgs/passcore/package.nix { }";
      description = "PassCore package to run.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 9038;
      description = "Port PassCore listens on.";
    };

    bind = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address PassCore binds to.";
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = lib.literalExpression ''
        {
          AppSettings__LdapHostnames__0 = "dc.example.com";
          AppSettings__LdapUsername = "svc-passcore@example.com";
          AppSettings__LdapSearchBase = "DC=example,DC=com";
          AppSettings__DefaultDomain = "example";
        }
      '';
      description = ''
        Extra environment variables for PassCore. Settings use the ASP.NET
        configuration naming scheme (`__` separates nested keys). Do not put
        secrets here, because the values end up in the world-readable Nix
        store; use `LDAPPasswordFile` instead.
      '';
    };

    settingsFile = lib.mkOption {
      type = lib.types.path;
      default = "${cfg.package}/appsettings.json.default";
      defaultText = lib.literalExpression "\"\${cfg.package}/appsettings.json.default\"";
      description = ''
        Base appsettings.json for PassCore, installed as
        /etc/passcore/appsettings.json. Override it with a file outside
        the Nix store if it contains site-specific values.
      '';
    };

    LDAPPasswordFile = lib.mkOption {
      type = absolutePath;
      example = "/run/secrets/passcore-ldap-password";
      description = ''
        Path to a file containing the LDAP bind password. It is loaded
        through systemd credentials and is not copied into the Nix store.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.dev.passcore.settings = {
      Kestrel__Endpoints__MyHttpEndpoint__Url = "http://${cfg.bind}:${toString cfg.port}";
    };

    environment.etc."passcore/appsettings.json" = {
      user = "passcore";
      group = "passcore";
      mode = "0400";
      source = cfg.settingsFile;
    };

    users.users.passcore = {
      isSystemUser = true;
      group = "passcore";
      home = "/var/lib/passcore";
      description = "PassCore service user";
    };
    users.groups.passcore = { };

    systemd.services.passcore = {
      description = "PassCore self-service password change utility";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      environment = cfg.settings // {
        HOME = "/var/lib/passcore";
      };

      script = ''
        export AppSettings__LdapPassword="$(<"$CREDENTIALS_DIRECTORY/password")"
        exec ${cfg.package.runtime}/bin/dotnet ${cfg.package}/Unosquare.PassCore.Web.dll
      '';

      serviceConfig = {
        User = "passcore";
        Group = "passcore";
        WorkingDirectory = cfg.package;
        StateDirectory = "passcore";
        LoadCredential = [ "password:${cfg.LDAPPasswordFile}" ];
        Restart = "on-failure";

        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateTmp = true;
        ProtectControlGroups = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        UMask = "0077";
      };
    };

    networking.firewall = lib.mkIf cfg.openFirewall {
      allowedTCPPorts = [ cfg.port ];
    };
  };
}
