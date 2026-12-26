{ pkgs }:

let
  xcc = pkgs.callPackage ./xcc/package.nix { };

  # Google's prebuilt "Chrome for Testing" browser (linux64, linux-arm64,
  # mac-x64, mac-arm64); chromium-headless wraps it in headless mode. This
  # replaces the old backends -- nixpkgs chromium on Linux (a full source
  # build) and google-chrome on Darwin. Chrome for Testing is unfree on every
  # platform, so building these needs NIXPKGS_ALLOW_UNFREE=1.
  chrome-for-testing = pkgs.callPackage ./chrome-for-testing/package.nix { };
in
{
  checkmate-backend = pkgs.callPackage ./checkmate-backend/package.nix { };

  checkmate-frontend = pkgs.callPackage ./checkmate-frontend/package.nix { };

  checkmate-capture = pkgs.callPackage ./checkmate-capture/package.nix { };

  traefik-proxy-admin = pkgs.callPackage ./traefik-proxy-admin/package.nix { };

  inherit xcc;

  inherit chrome-for-testing;

  nxlog-ce = pkgs.callPackage ./nxlog-ce/package.nix { inherit xcc; };

  future-cyan-hyprcursor = pkgs.callPackage ./future-cyan-hyprcursor/package.nix { };

  chromium-headless = pkgs.callPackage ./chromium-headless/package.nix {
    inherit chrome-for-testing;
  };

  inbuxa-server = pkgs.callPackage ./inbuxa-server/package.nix { };

  inbuxa-admin = pkgs.callPackage ./inbuxa-admin/package.nix { };

  inbuxa-webmail = pkgs.callPackage ./inbuxa-webmail/package.nix { };

  inbuxa-cli = pkgs.callPackage ./inbuxa-cli/package.nix { };

  shuffle-backend = pkgs.callPackage ./shuffle-backend/package.nix { };

  shuffle-frontend = pkgs.callPackage ./shuffle-frontend/package.nix { };

  shuffle-worker = pkgs.callPackage ./shuffle-worker/package.nix { };

  shuffle-orborus = pkgs.callPackage ./shuffle-orborus/package.nix { };

}
# passcore is Linux-only (meta.platforms excludes darwin); evaluating it on
# darwin breaks `nix flake check`, so it is only exposed on Linux.
// pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
  passcore = pkgs.callPackage ./passcore/package.nix { };
}
  # apfel needs the host Command Line Tools and FoundationModels, and splash
  # builds its Metal kernels with the host Xcode toolchain; both are only exposed
  # on Darwin.
  // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  apfel = pkgs.callPackage ./apfel/package.nix { };
  splash = pkgs.callPackage ./splash/package.nix { };
}
