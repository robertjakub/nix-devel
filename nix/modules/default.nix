{
  checkmate-server = import ./checkmate-server.nix;

  checkmate-capture = import ./checkmate-capture.nix;

  traefik-proxy-admin = import ./traefik-proxy-admin.nix;

  nxlog-ce = import ./nxlog-ce.nix;

  passcore = import ./passcore.nix;

  inbuxa-server = import ./inbuxa-server.nix;

  inbuxa-admin = import ./inbuxa-admin.nix;

  inbuxa-webmail = import ./inbuxa-webmail.nix;

  shuffle = import ./shuffle.nix;

  shuffle-orborus = import ./shuffle-orborus.nix;

  shuffle-worker = import ./shuffle-worker.nix;
}
