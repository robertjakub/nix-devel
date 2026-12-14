{pkgs}:
# Updater for traefik-proxy-admin (see traefik-proxy-admin-update.sh). Exposed
# as the `traefik-proxy-admin-update` flake app:
# `nix run .#traefik-proxy-admin-update -- --check`.
pkgs.writeShellApplication {
  name = "traefik-proxy-admin-update";
  runtimeInputs = with pkgs; [
    coreutils
    gawk
    gnugrep
    gnused
    curl
    nix
  ];
  text = builtins.readFile ./traefik-proxy-admin-update.sh;
}
