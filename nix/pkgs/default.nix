{ pkgs }:

let
  xcc = pkgs.callPackage ./xcc/package.nix { };
in
{
  checkmate-server = pkgs.callPackage ./checkmate/package.nix { };

  checkmate-capture = pkgs.callPackage ./checkmate-capture/package.nix { };

  traefik-proxy-admin = pkgs.callPackage ./traefik-proxy-admin/package.nix { };

  inherit xcc;

  nxlog-ce = pkgs.callPackage ./nxlog-ce/package.nix { inherit xcc; };

  future-cyan-hyprcursor = pkgs.callPackage ./future-cyan-hyprcursor/package.nix { };

  passcore = pkgs.callPackage ./passcore/package.nix { };
}
