{
  checkmate-backend = import ./checkmate-backend.nix;

  checkmate-frontend = import ./checkmate-frontend.nix;

  checkmate-capture = import ./checkmate-capture.nix;

  traefik-proxy-admin = import ./traefik-proxy-admin.nix;

  nxlog-ce = import ./nxlog-ce.nix;

  passcore = import ./passcore.nix;

  inbuxa-server = import ./inbuxa-server.nix;

  inbuxa-admin = import ./inbuxa-admin.nix;

  inbuxa-webmail = import ./inbuxa-webmail.nix;

  shuffle-backend = import ./shuffle-backend.nix;

  shuffle-frontend = import ./shuffle-frontend.nix;

  shuffle-orborus = import ./shuffle-orborus.nix;

  shuffle-worker = import ./shuffle-worker.nix;
}
