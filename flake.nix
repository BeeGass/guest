{
  description = "A place for your code on another machine, for as long as it needs it";

  inputs = {
    # The rolling branch, because it has the newest release of most tools.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The newest Rust. The one in nixpkgs is some weeks behind.
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
    }:
    let
      inherit (nixpkgs) lib;
      inherit ((fromTOML (builtins.readFile ./Cargo.toml)).workspace.package) version repository;
      each =
        make:
        lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
          system: make nixpkgs.legacyPackages.${system}
        );
      rust = pkgs: (rust-overlay.lib.mkRustBin { } pkgs).fromRustupToolchainFile ./rust-toolchain.toml;
      # What the check of the style needs, and nothing else.
      style = pkgs: [
        pkgs.actionlint
        pkgs.lychee
        pkgs.markdownlint-cli
        pkgs.nixfmt
        pkgs.shellcheck
        pkgs.shfmt
      ];
    in
    {
      # The program: nix run github:BeeGass/guest -- --help
      packages = each (
        pkgs:
        let
          platform = pkgs.makeRustPlatform {
            cargo = rust pkgs;
            rustc = rust pkgs;
          };
        in
        {
          default = platform.buildRustPackage {
            pname = "guest";
            inherit version;
            src = self;
            cargoLock.lockFile = ./Cargo.lock;
            cargoBuildFlags = [ "--package=guest" ];
            # Every test, among them that of the examples in the documentation.
            checkType = "debug";
            cargoTestFlags = [ "--workspace" ];
            nativeCheckInputs = [ pkgs.git ];
            meta = {
              description = "A place for your code on another machine, for as long as it needs it";
              homepage = repository;
              changelog = "${repository}/blob/main/CHANGELOG.md";
              license = lib.licenses.mit;
              mainProgram = "guest";
            };
          };
        }
      );

      # Every tool: nix develop
      devShells = each (pkgs: {
        default = pkgs.mkShell {
          packages = [
            (rust pkgs)
            pkgs.elan
            pkgs.git
            # It would come with Java 8. This is the newest one with long support.
            (pkgs.tlaplus.override { jre8 = pkgs.jdk25_headless; })
          ]
          ++ style pkgs;
        };
      });

      # The package with its tests, and the style: nix flake check
      checks = each (pkgs: {
        package = self.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
          preCheck = ''
            cargo fmt --all --check
            cargo clippy --offline --workspace --all-targets -- -D warnings
          '';
          postCheck = "cargo run --offline --package figures -- --check";
        };
        # lychee wants certificates, also when it does not ask any server.
        style = pkgs.runCommand "guest-style" { nativeBuildInputs = style pkgs ++ [ pkgs.cacert ]; } ''
          cd ${self}
          nixfmt --check *.nix
          shfmt --diff tools/*.sh crates/guest/src/*.sh
          shellcheck tools/*.sh
          shellcheck --shell=sh crates/guest/src/*.sh
          actionlint -config-file .github/actionlint.yaml .github/workflows/*.yml
          markdownlint .
          lychee --offline --include-fragments --no-progress '**/*.md'
          touch "$out"
        '';
      });

      formatter = each (pkgs: pkgs.nixfmt);
    };
}
