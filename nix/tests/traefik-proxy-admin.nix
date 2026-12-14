# Run this test with NIXPKGS_ALLOW_UNFREE=1
{ lib, ... }:
let
  # openssl rand -base64 48
  adminSecret = "Q8ORxYlk+Gu3+ctF0UTsgUd4EQU1IK6h32EFywWICPfXMMVUD+YQWbNKTBnpvMM2";
  dbURL = "postgresql://traefik-proxy-admin@/traefik-proxy-admin?host=/run/postgresql";
in
{
  name = "traefik-proxy-admin";
  meta.maintainers = with lib.maintainers; [ robertjakub ];

  nodes.machine =
    { pkgs, ... }:
    {
      services.postgresql = {
        enable = true;
        package = pkgs.postgresql_17;
        ensureUsers = [
          {
            name = "traefik-proxy-admin";
            ensureDBOwnership = true;
          }
        ];
        ensureDatabases = [ "traefik-proxy-admin" ];
      };

      services.dev.traefik-proxy-admin = {
        enable = true;
        databaseURIFile = "/run/traefik-proxy-admin-db";
        adminAuthSecretFile = "/run/traefik-proxy-admin-secret";
        settings = {
          PORT = 3133;
          HOSTNAME = "127.0.0.1";
          ADMIN_COOKIE_SECURE = false;
        };
      };
    };

  testScript = ''
    machine.start()
    machine.execute("echo \"${adminSecret}\" > /run/traefik-proxy-admin-secret && chmod 400 /run/traefik-proxy-admin-secret")
    machine.execute("echo \"${dbURL}\" > /run/traefik-proxy-admin-db && chmod 400 /run/traefik-proxy-admin-db")

    machine.wait_for_unit("postgresql.target")
    machine.wait_for_unit("traefik-proxy-admin.service")
    machine.wait_for_open_port(3133)
    machine.succeed("curl -sSfL http://127.0.0.1:3133/ > /dev/null")

    machine.shutdown()
  '';
}
