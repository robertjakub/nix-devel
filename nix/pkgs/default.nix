{ pkgs }:

let
  xcc = pkgs.callPackage ./xcc/package.nix { };

  # Google's prebuilt "Chrome for Testing" browser (linux64, linux-arm64,
  # mac-x64, mac-arm64); chromium-headless wraps it in headless mode. This
  # replaces the old backends -- nixpkgs chromium on Linux (a full source
  # build) and google-chrome on Darwin. Chrome for Testing is unfree on every
  # platform, so building these needs NIXPKGS_ALLOW_UNFREE=1.
  chrome-for-testing = pkgs.callPackage ./chrome-for-testing/package.nix { };

  # Experimental Chromium 159 ported to aarch64-darwin: the fork under
  # experiments/chromium-darwin (see its README). Non-hermetic: the build
  # needs the host Xcode; the fork's chromium derivation sets __noChroot,
  # which requires sandbox = relaxed (the nix-darwin default) -- build
  # purely with `nix build .#chromium-darwin`. Free (bsd3), unlike the
  # unfree Chrome for Testing artifacts. Lazy: only forced where referenced
  # (the Darwin-only block).
  chromium-darwin = pkgs.lib.callPackageWith pkgs ../../experiments/chromium-darwin { };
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

  chromedriver = pkgs.callPackage ./chromedriver/package.nix { };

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
  # apfel needs the host Command Line Tools and FoundationModels, splash
  # builds its Metal kernels with the host Xcode toolchain, and the
  # chromium-darwin port needs a non-hermetic build against the host Xcode
  # (experiments/chromium-darwin/README.md); these are only exposed on Darwin.
  // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
  apfel = pkgs.callPackage ./apfel/package.nix { };
  splash = pkgs.callPackage ./splash/package.nix { };

  inherit chromium-darwin;

  chromium-headless-experimental =
    pkgs.callPackage ./chromium-headless/package.nix {
      inherit chrome-for-testing;
      experimentalBrowser = chromium-darwin;
    };

  # Same source build as chromium-darwin => chromedriver and browser are
  # version-matched by construction; the fork's wrapper already bakes
  # --browser-path into bin/chromedriver, so WebDriver clients need no
  # binary capability.
  chromedriver-experimental = pkgs.runCommand "chromedriver-experimental" {
    nativeBuildInputs = [ pkgs.coreutils ];
  } ''
    mkdir -p $out/bin
    ln -s ${chromium-darwin}/bin/chromedriver $out/bin/chromedriver
  '';
}
