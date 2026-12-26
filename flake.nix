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

      darwinModules = import ./nix/darwin;

      overlays.default = final: _prev: {
        dev = import ./nix/pkgs { pkgs = final; };
      };

      apps = forAllSystems ({ pkgs, ... }:
        let
          app = description: drv: {
            type = "app";
            program = pkgs.lib.getExe drv;
            meta.description = description;
          };
        in
        {
          inbuxa-update = app "Bump inbuxa-* packages to newer upstream tags and repair their hashes"
            (import ./nix/apps/inbuxa.nix { inherit pkgs; });
          checkmate-update = app "Bump checkmate-backend, checkmate-frontend and checkmate-capture and repair their hashes"
            (import ./nix/apps/checkmate.nix { inherit pkgs; });
          traefik-proxy-admin-update = app "Bump traefik-proxy-admin and repair its hashes"
            (import ./nix/apps/traefik-proxy-admin.nix { inherit pkgs; });
          pkgs-update = app "Bump xcc, apfel, splash, future-cyan-hyprcursor, passcore and repair their hashes (nxlog-ce, chrome-for-testing: check only)"
            (import ./nix/apps/pkgs.nix { inherit pkgs; });
        });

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
