{
  description = "OpenDeck plugin for the Mirabox Stream Dock 293 V3 and Fifine stream controller";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      cargoToml = builtins.fromTOML (builtins.readFile ./Cargo.toml);
      pluginId = "com.github.grizbeard.opendeck-mirabox293v3.sdPlugin";
    in
    {
      packages = forAllSystems (pkgs: {
        opendeck-mirabox293v3 = pkgs.rustPlatform.buildRustPackage {
          pname = cargoToml.package.name;
          inherit (cargoToml.package) version;

          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.unions [
              ./Cargo.toml
              ./Cargo.lock
              ./src
              ./assets
              ./manifest.json
              ./40-opendeck-mirabox293v3.rules
            ];
          };

          cargoLock.lockFile = ./Cargo.lock;

          postInstall = ''
            # OpenDeck plugin directory layout, as produced by package.py
            plugin="$out/share/opendeck/plugins/${pluginId}"
            mkdir -p "$plugin"
            cp -r assets manifest.json "$plugin/"
            install -Dm755 "$out/bin/opendeck-mirabox293v3" "$plugin/opendeck-mirabox293v3-linux"

            # udev rules granting access to the devices
            install -Dm644 40-opendeck-mirabox293v3.rules \
              "$out/lib/udev/rules.d/40-opendeck-mirabox293v3.rules"
          '';

          meta = {
            description = "OpenDeck plugin for the Mirabox Stream Dock 293 V3 and Fifine stream controller";
            homepage = "https://github.com/Grizbeard/opendeck-mirabox293v3";
            license = pkgs.lib.licenses.gpl3Only;
            mainProgram = "opendeck-mirabox293v3";
            platforms = pkgs.lib.platforms.linux;
          };
        };

        default = self.packages.${pkgs.stdenv.hostPlatform.system}.opendeck-mirabox293v3;
      });

      apps = forAllSystems (pkgs: {
        # `nix run .#install`: copies the plugin into OpenDeck's plugins directory
        install = {
          type = "app";
          meta.description = "Install the plugin into OpenDeck's plugins directory";
          program = pkgs.lib.getExe (
            pkgs.writeShellApplication {
              name = "install-opendeck-mirabox293v3";
              runtimeInputs = [
                pkgs.coreutils
                pkgs.procps
              ];
              text = ''
                src="${
                  self.packages.${pkgs.stdenv.hostPlatform.system}.opendeck-mirabox293v3
                }/share/opendeck/plugins/${pluginId}"
                plugins="''${XDG_CONFIG_HOME:-$HOME/.config}/opendeck/plugins"
                dest="$plugins/${pluginId}"

                mkdir -p "$plugins"
                rm -rf "$dest"
                # Store files are read-only; make the copy writable so it can be replaced later
                cp -r --no-preserve=mode "$src" "$dest"
                chmod +x "$dest/opendeck-mirabox293v3-linux"

                echo "Installed plugin to $dest"
                # Process names are truncated to 15 characters, hence ".opendeck-wrapp"
                if pgrep -x 'opendeck|\.opendeck-wrapp' >/dev/null; then
                  echo "OpenDeck is running: restart it to load the new plugin version"
                fi
              '';
            }
          );
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.opendeck-mirabox293v3 ];
          packages = with pkgs; [
            rust-analyzer
            clippy
            rustfmt
            python3
          ];
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
