{pkgs}:
# Updater for the packages without a dedicated updater (see pkgs-update.sh).
# Exposed as the `pkgs-update` flake app: `nix run .#pkgs-update -- --check`.
pkgs.writeShellApplication {
  name = "pkgs-update";
  runtimeInputs = with pkgs; [
    coreutils
    gawk
    gnugrep
    gnused
    curl
    jq
    nix
  ];
  text = builtins.readFile ./pkgs-update.sh;
}
