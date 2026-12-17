# services.dev.checkmate-capture

NixOS module for the Checkmate capture agent, a monitoring agent that collects host hardware information and exposes it over a REST API.

## Import

```nix
{
  imports = [ inputs.nix-devel.nixosModules.checkmate-capture ];
}
```

## Examples

Minimal:

```nix
{
  services.dev.checkmate-capture = {
    enable = true;
    apiSecretFile = "/run/secrets/checkmate-capture-api";
  };
}
```

Open the port in the firewall:

```nix
{
  services.dev.checkmate-capture = {
    enable = true;
    apiSecretFile = "/run/secrets/checkmate-capture-api";
    openFirewall = true;
    port = 59232;
  };
}
```

## Options

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enable the agent. |
| `package` | `pkgs.callPackage ../pkgs/checkmate-capture/package.nix { }` | Package to run. |
| `ginMode` | `"release"` | Gin framework mode: `release` or `debug`. |
| `port` | `59232` | Listen port. |
| `openFirewall` | `false` | Open `port` in the firewall. |
| `apiSecretFile` | required | API secret file (string path, not a Nix path). |

## Querying the agent

```sh
curl http://127.0.0.1:59232/health
curl -H "Authorization: Bearer <secret>" http://127.0.0.1:59232/api/v1/metrics/host
```

## Notes

- The secret is passed through systemd `LoadCredential`.
- The agent runs as a dynamic user.
- The package is upstream `bluewave-labs/capture` tag `v2.0.1`. Build it with `nix build .#checkmate-capture`; its Go tests are disabled in the package.
- The `checkmate-capture` VM test has not been run yet.
