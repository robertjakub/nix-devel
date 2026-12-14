{
  description = "nix-devel: oom's Nix playground";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system:
          f {
            pkgs = import nixpkgs { inherit system; };
            inherit system;
          });
    in
    {
      packages = forAllSystems ({ pkgs, ... }:
        import ./nix/pkgs { inherit pkgs; });

      nixosModules = import ./nix/modules;

      overlays.default = final: _prev: {
        dev = import ./nix/pkgs { pkgs = final; };
      };

      devShells = forAllSystems ({ pkgs, ... }: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            git
            nixpkgs-fmt
            nil
          ];
        };
      });

      formatter = forAllSystems ({ pkgs, ... }:
        pkgs.writeShellScriptBin "formatter" ''exec ${pkgs.nixpkgs-fmt}/bin/nixpkgs-fmt "''${@:-.}"'');

      checks = forAllSystems ({ pkgs, system }:
        import ./nix/tests {
          inherit pkgs system;
          packages = self.packages.${system};
        });
    };
}
