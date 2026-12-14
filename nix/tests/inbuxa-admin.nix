{ lib, ... }:
{
  name = "inbuxa-admin";
  meta.maintainers = with lib.maintainers; [ robertjakub ];

  defaults.imports = [ ../modules/inbuxa-admin.nix ];

  nodes.machine =
    { ... }:
    {
      services.dev.inbuxa-admin = {
        enable = true;
        webServer = "caddy";
        domain = "admin.test";
        oauthClientId = "console-test";
      };
    };

  testScript = ''
    machine.start()

    machine.wait_for_unit("caddy.service")
    machine.wait_for_open_port(80)

    # The console is served under its virtual host, with the oauth client id baked in.
    machine.succeed("curl -sSfL -H 'Host: admin.test' http://127.0.0.1/ | grep 'oauth-client-id\" content=\"console-test\"'")

    machine.shutdown()
  '';
}
