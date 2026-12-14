{ pkgs, system, packages }:

pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  checkmate-server = pkgs.testers.runNixOSTest ./checkmate-server.nix;
  checkmate-server-caddy = pkgs.testers.runNixOSTest ./checkmate-server-caddy.nix;
  checkmate-capture = pkgs.testers.runNixOSTest ./checkmate-capture.nix;
  traefik-proxy-admin = pkgs.testers.runNixOSTest ./traefik-proxy-admin.nix;
}
