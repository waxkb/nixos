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

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    glide = {
      url = "github:glide-browser/glide.nix";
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

    pi-bolt = {
      url = "github:Shrub24/Pi-Bolt.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pixtuoid = {
      url = "github:waxkb/pixtuoid/combined";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rex-rune.url = "github:shuv1337/rex-rune";

    rex.url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";

    umbriel = {
      url = "github:noctalia-dev/umbriel/cachix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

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

      # Minimal systems baked into the installer ISO. After the ISO lays one
      # down and the machine reboots, the real host configuration is pushed
      # from the workstation with `deploy .#<host>`.
      bootstrapGeneric = lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ ./modules/installer/bootstrap.nix ];
        specialArgs = { inherit inputs; };
      };

      bootstrapMacbook = lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ ./modules/installer/bootstrap-macbook.nix ];
        specialArgs = { inherit inputs; };
      };

      installerIso = lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ ./modules/installer/iso.nix ];
        specialArgs = {
          inherit inputs self;
          bootstraps = {
            generic = bootstrapGeneric.config.system.build.toplevel;
            macbook = bootstrapMacbook.config.system.build.toplevel;
          };
        };
      };

      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    in
    {
      nixosConfigurations = lib.mapAttrs (_: host: host.config) hosts // {
        bootstrap = bootstrapGeneric;
        bootstrap-macbook = bootstrapMacbook;
        installer-iso = installerIso;
      };

      packages.x86_64-linux = {
        default = inputs.fenix.packages.x86_64-linux.minimal.toolchain;

        iso = installerIso.config.system.build.isoImage;

        # Workstation-side helper: pulls the installer's machine facts from a
        # freshly bootstrapped host and scaffolds hosts/<name>/ in this repo.
        new-host = pkgs.writeShellScriptBin "new-host" ''
          export PATH="${
            lib.makeBinPath [
              pkgs.coreutils
              pkgs.gnused
              pkgs.git
              pkgs.jq
              pkgs.openssh
              pkgs.tailscale
            ]
          }:$PATH"
          ${builtins.readFile ./installer/new-host.sh}
        '';
      };

      deploy.nodes = lib.mapAttrs' (
        name: host:
        lib.nameValuePair name {
          hostname = host.meta.deploy.hostname or name;
          sshOpts = [
            "-o"
            "StrictHostKeyChecking=accept-new"
          ];
          profiles.system = {
            sshUser = host.meta.deploy.sshUser or "root";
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
