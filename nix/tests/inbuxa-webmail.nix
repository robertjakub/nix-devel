{ lib, ... }:
let
  appSecret = "inbuxa-webmail-test-secret";
in
{
  name = "inbuxa-webmail";
  meta.maintainers = with lib.maintainers; [ robertjakub ];

  defaults.imports = [ ../modules/inbuxa-webmail.nix ];

  nodes.machine =
    { ... }:
    {
      services.dev.inbuxa-webmail = {
        enable = true;
        mailServerUrl = "http://127.0.0.1:9";
        credentials.APP_SECRET = "/run/inbuxa-webmail-app-secret";
      };
    };

  testScript = ''
    machine.start()

    machine.execute("echo \"${appSecret}\" > /run/inbuxa-webmail-app-secret && chmod 400 /run/inbuxa-webmail-app-secret")
    machine.wait_for_unit("inbuxa-webmail.service")
    machine.wait_for_open_port(8080)
    machine.succeed("curl -sSfL http://127.0.0.1:8080/ > /dev/null")

    machine.shutdown()
  '';
}
