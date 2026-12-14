{ pkgs }:

{
  checkmate-server = pkgs.callPackage ./checkmate/package.nix { };

  checkmate-capture = pkgs.callPackage ./checkmate-capture/package.nix { };

  traefik-proxy-admin = pkgs.callPackage ./traefik-proxy-admin/package.nix { };
}
