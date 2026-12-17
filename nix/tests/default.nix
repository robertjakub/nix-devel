{ pkgs, system, packages }:

pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  checkmate-single-host = pkgs.testers.runNixOSTest ./checkmate-single-host.nix;
  checkmate-single-host-caddy = pkgs.testers.runNixOSTest ./checkmate-single-host-caddy.nix;
  checkmate-capture = pkgs.testers.runNixOSTest ./checkmate-capture.nix;
  traefik-proxy-admin = pkgs.testers.runNixOSTest ./traefik-proxy-admin.nix;
  inbuxa-server = pkgs.testers.runNixOSTest ./inbuxa-server.nix;
  inbuxa-admin = pkgs.testers.runNixOSTest ./inbuxa-admin.nix;
  inbuxa-webmail = pkgs.testers.runNixOSTest ./inbuxa-webmail.nix;
}
