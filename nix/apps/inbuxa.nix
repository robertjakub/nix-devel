{pkgs}:
# Updater for the inbuxa-* packages (see inbuxa-update.sh). Exposed as the
# `inbuxa-update` flake app: `nix run .#inbuxa-update -- --check`.
pkgs.writeShellApplication {
  name = "inbuxa-update";
  runtimeInputs = with pkgs; [
    coreutils
    gawk
    gnugrep
    gnused
    curl
    nix
  ];
  text = builtins.readFile ./inbuxa-update.sh;
}
