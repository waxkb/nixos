{
  description = "waxkb NixOS flake";

  inputs = {
    # keep-sorted start block=yes newline_separated=yes prefix_order=nixpkgs
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # Betelgeuse, a llama.cpp fork (local inference engine for Qwen4-class
    # MoE models). Ships upstream llama.cpp's build-style flake verbatim:
    # packages, overlay, legacyPackages — not just a dev shell.
    betelgeuse = {
      url = "github:Betelgeuse-AI/Betelgeuse";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    glide = {
      url = "github:glide-browser/glide.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hjem = {
      url = "github:feel-co/hjem";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ncro = {
      url = "github:manic-systems/ncro";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-core = {
      url = "github:manic-systems/nixos-core";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    noctalia = {
      url = "github:noctalia-dev/noctalia";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pi = {
      url = "github:lukasl-dev/pi.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pi-bolt-nix = {
      url = "github:Shrub24/Pi-Bolt.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    skwd-wall = {
      url = "github:liixini/skwd-wall/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    spotatui = {
      url = "github:LargeModGames/spotatui";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    umbriel.url = "github:noctalia-dev/umbriel/cachix";

    yami = {
      url = "github:Trendorin/yami";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # keep-sorted end
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      deploy-rs,
      ...
    }:
    let
      lib = nixpkgs.lib;

      hostNames = builtins.attrNames (
        lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts)
      );

      mkHost =
        name:
        let
          meta = import (./hosts + "/${name}/meta.nix");
        in
        {
          inherit meta;
          config = lib.nixosSystem {
            system = meta.system;
            modules = [
              # Hostname defaults to the host directory name (single source of
              # truth); host modules listed later can still override it.
              { networking.hostName = name; }
              (./hosts + "/${name}")
              ./modules/global
            ];
            specialArgs = { inherit inputs; };
          };
        };

      hosts = lib.genAttrs hostNames mkHost;

      deployedHosts = lib.filterAttrs (_: host: host.meta.deploy.enable or false) hosts;
    in
    {
      nixosConfigurations = lib.mapAttrs (_: host: host.config) hosts;

      # The Pi-Bolt payload on its own, so a plugin bump in
      # pkgs/pi-bolt-plugins can be checked without a system build:
      # `nix build .#pi-bolt`, or `nix build .#pi-bolt-plugins.<plugin>`.
      packages = lib.genAttrs (lib.unique (map (host: host.meta.system) (builtins.attrValues hosts))) (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system}.extend inputs.pi-bolt-nix.overlays.default;
          plugins = import ./pkgs/pi-bolt-plugins { inherit pkgs; };
          payload = pkgs.pi-bolt.withPlugins (_: builtins.attrValues plugins);
        in
        {
          pi-bolt-plugins = plugins;
          default = payload;
          pi-bolt = payload;
        }
      );

      deploy.nodes = lib.mapAttrs' (
        name: host:
        lib.nameValuePair name {
          hostname = host.meta.deploy.hostname or name;
          profiles.system = {
            sshUser = host.meta.deploy.sshUser;
            user = "root";
            path = deploy-rs.lib.${host.meta.system}.activate.nixos host.config;
          };
        }
      ) deployedHosts;

      checks = lib.mapAttrs (
        system: deployLib:
        deployLib.deployChecks self.deploy
        // {
          keep-sorted =
            let
              pkgs = nixpkgs.legacyPackages.${system};
            in
            pkgs.runCommandLocal "keep-sorted-check"
              {
                nativeBuildInputs = [ pkgs.keep-sorted ];
              }
              ''
                find ${./.} -type f -name '*.nix' -print0 \
                  | xargs -0 keep-sorted --mode=lint
                touch $out
              '';
        }
      ) deploy-rs.lib;

      formatter = lib.mapAttrs (
        system: _:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        pkgs.writeShellApplication {
          name = "fmt";
          runtimeInputs = [
            pkgs.keep-sorted
            pkgs.nixfmt-rs
          ];
          text = ''
            if [ "$#" -eq 0 ]; then
              set -- .
            fi

            files=()
            for path in "$@"; do
              if [ -d "$path" ]; then
                while IFS= read -r -d "" file; do
                  files+=("$file")
                done < <(
                  find "$path" -type f -name '*.nix' \
                    -not -path '*/.git/*' \
                    -not -path '*/result/*' \
                    -not -name 'hardware-configuration.nix' \
                    -print0
                )
              else
                files+=("$path")
              fi
            done

            if [ "''${#files[@]}" -eq 0 ]; then
              exit 0
            fi

            keep-sorted "''${files[@]}"
            nixfmt "''${files[@]}"
          '';
        }
      ) deploy-rs.lib;
    };
}
