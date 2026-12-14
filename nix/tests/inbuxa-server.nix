{ lib, ... }:
{
  name = "inbuxa-server";
  meta.maintainers = with lib.maintainers; [ robertjakub ];

  defaults.imports = [ ../modules/inbuxa-server.nix ];

  nodes.machine =
    { ... }:
    {
      services.dev.inbuxa-server = {
        enable = true;
        # No settings: first boot serves the setup wizard on httpPort.
        httpPort = 8080;
      };
    };

  testScript = ''
    machine.start()

    machine.wait_for_unit("inbuxa-server.service")
    machine.wait_for_open_port(8080)
    machine.succeed("curl -sSfL http://127.0.0.1:8080/ > /dev/null")

    # The service must run as the dedicated inbuxa user, not root.
    machine.succeed("test \"$(systemctl show -p User --value inbuxa-server.service)\" = inbuxa")

    machine.shutdown()
  '';
}
