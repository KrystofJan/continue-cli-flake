{
  description = "Continue CLI - AI-powered coding assistant command-line interface";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
        };

        # Node.js version - must match the source below
        nodejsVersion = "20.18.1";

        # Base nodejs package from nixpkgs
        nodejsBase = pkgs.nodejs_20;

        # Create a nodejs derivation with the src attribute exposed
        # This is needed because flakes don't expose .src on derivations
        nodejs = nodejsBase // {
          src = pkgs.fetchurl {
            url = "https://nodejs.org/dist/v${nodejsVersion}/node-v${nodejsVersion}.tar.xz";
            hash = "sha256-kd9D+KtsP3voFSLXMxPb3VY0u8oijvDm2Taf4KuMzNA=";
          };
        };

        # Import node2nix-generated expressions
        nodeEnv = import ./node-env.nix {
          inherit (pkgs) stdenv lib runCommand writeTextFile writeShellScript;
          inherit pkgs nodejs;
          python2 = pkgs.python3;  # node2nix generates python2 reference, but we use python3
          libtool = if pkgs.stdenv.isDarwin then pkgs.darwin.cctools else null;
        };

        # Import the generated node packages
        nodePackages = import ./node-packages.nix {
          inherit (pkgs) fetchurl nix-gitignore stdenv lib fetchgit;
          inherit nodeEnv;
        };

        # The Continue CLI package
        continue-cli = nodePackages."@continuedev/cli";

      in {
        packages = {
          default = continue-cli;
          continue-cli = continue-cli;
        };

        # Development shell with the CLI available
        devShells.default = pkgs.mkShell {
          buildInputs = [
            continue-cli
            nodejsBase
            pkgs.node2nix
          ];

          shellHook = ''
            echo "Continue CLI development shell"
            echo "Run 'cn' to use the Continue CLI"
            echo ""
            echo "To regenerate node2nix expressions:"
            echo "  node2nix -i node-packages.json -o node-packages.nix -c default.nix"
          '';
        };
      }
    ) // {
      # Expose the overlay at the flake level for use in other flakes
      overlays.default = final: prev: {
        continue-cli = self.packages.${prev.system}.continue-cli;
      };
    };
}

