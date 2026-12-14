{
  checkmate-server = import ./checkmate-server.nix;

  checkmate-capture = import ./checkmate-capture.nix;

  traefik-proxy-admin = import ./traefik-proxy-admin.nix;
}
