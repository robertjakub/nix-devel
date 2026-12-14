{ pkgs, system, packages }:

pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  checkmate-server = pkgs.testers.runNixOSTest ./checkmate-server.nix;
  checkmate-server-caddy = pkgs.testers.runNixOSTest ./checkmate-server-caddy.nix;
  checkmate-capture = pkgs.testers.runNixOSTest ./checkmate-capture.nix;
  traefik-proxy-admin = pkgs.testers.runNixOSTest ./traefik-proxy-admin.nix;
  inbuxa-server = pkgs.testers.runNixOSTest ./inbuxa-server.nix;
  inbuxa-admin = pkgs.testers.runNixOSTest ./inbuxa-admin.nix;
  inbuxa-webmail = pkgs.testers.runNixOSTest ./inbuxa-webmail.nix;
}
