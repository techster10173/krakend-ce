{
  description = "KrakenD-CE — high performance, open source API Gateway";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    let
      version = self.shortRev or self.dirtyShortRev or "unknown";
    in
    # System-independent outputs (NixOS module + overlay).
    {
      nixosModules.default = import ./nix/module.nix self;
      nixosModules.krakend = self.nixosModules.default;

      # Compose the package into your own nixpkgs: `overlays = [ krakend.overlays.default ]`.
      overlays.default = final: _prev: {
        krakend = final.callPackage ./nix/package.nix {
          inherit version;
          src = self;
        };
      };
    }
    // flake-utils.lib.eachDefaultSystem (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ self.overlays.default ];
        };
        krakend = pkgs.krakend;
      in
      {
        packages.default = krakend;
        packages.krakend = krakend;

        apps.default = {
          type = "app";
          program = "${krakend}/bin/krakend";
        };

        devShells.default = pkgs.mkShell {
          packages = [
            pkgs.go
            pkgs.gopls
            pkgs.gotools
          ];
        };

        formatter = pkgs.nixfmt;

        checks = {
          package = krakend;
        }
        # A real VM test of the NixOS module — Linux only (needs KVM).
        // nixpkgs.lib.optionalAttrs (nixpkgs.lib.hasSuffix "-linux" system) {
          module = pkgs.testers.nixosTest (import ./nix/tests/krakend.nix self.nixosModules.default);
        };
      }
    );
}
