{pkgs}:
# Updater for the checkmate-* packages (see checkmate-update.sh). Exposed as
# the `checkmate-update` flake app: `nix run .#checkmate-update -- --check`.
pkgs.writeShellApplication {
  name = "checkmate-update";
  runtimeInputs = with pkgs; [
    coreutils
    gawk
    gnugrep
    gnused
    curl
    nix
  ];
  text = builtins.readFile ./checkmate-update.sh;
}
