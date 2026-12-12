# nixos

Personal NixOS flake. Hosts are discovered automatically; optional software
is one module per file under `modules/optional/`.

## Layout

```text
flake.nix                 # auto-discovers hosts/, builds deploy.nodes from meta.nix
hosts/<name>/
  default.nix             # imports hardware + configuration + modules
  configuration.nix       # host identity, filesystems, stateVersion
  hardware-configuration.nix
  modules.nix             # selected hardware + optional modules
  meta.nix                # architecture and deploy-rs settings
modules/global/           # non-optional system base
modules/hardware/         # CPU/GPU/laptop modules
modules/optional/         # everything that can be added or left out
pkgs/pi-bolt-plugins/     # Pi extensions compiled into the pi-bolt launcher
```

A host is added or removed simply by creating/removing its directory; there is
no host list in `flake.nix` to edit.

## Optional modules

The installer discovers modules by listing `modules/optional/*.nix`, so adding
a new file is enough to make it selectable. Optional metadata is read from the
first comment lines:

```nix
# description: Short text shown in the installer prompt
# requires: another-module   # comma-separated, auto-included if selected
# installer-default: yes     # optional; defaults to no
```

Cohesive feature modules (for example `desktop.nix`, `pipewire.nix`,
`fonts.nix`) sit alongside per-application modules.

## Pi-Bolt plugins

`modules/optional/pi-bolt.nix` compiles every plugin in `pkgs/pi-bolt-plugins`
into the launcher, so they load as built-ins instead of interpreted
`~/.pi/agent` copies (`pi-bolt doctor` lists them).

npm pins live in `pkgs/pi-bolt-plugins/pins.json`, one `version` + `hash` per
package. Refresh them with:

```sh
./pkgs/pi-bolt-plugins/update.sh                    # latest, every pin
./pkgs/pi-bolt-plugins/update.sh pi-context-usage   # one
./pkgs/pi-bolt-plugins/update.sh pi-context-usage@2.2.0
nix build .#pi-bolt                                # and check it compiles
```

The script reads npm's own `dist.integrity`, which is the SRI hash the fetcher
wants, so a bump is one request per package and never a fake-hash rebuild. The
rtk extension is not pinned: it is taken from the source of the `rtk` package
nixpkgs installs, so a nixpkgs bump moves both.

## deploy-rs

`hosts/<name>/meta.nix` controls deployment:

```nix
{
  system = "x86_64-linux";
  deploy = {
    enable = true;
    hostname = "10.0.0.43";
    sshUser = "root";
  };
}
```

Only hosts with `deploy.enable = true` become `deploy.nodes.<name>`. The flake
still runs `deployChecks`.

## Installer

The installer lives in the companion ISO repo (`~/iso/install.sh`) and is baked
into the live image. It prompts for system information, detects CPU/GPU/laptop
hardware, loops through every optional module, optionally registers the host
with deploy-rs, and commits the new `hosts/<name>/` directory so Nix flakes can
see it.

## Formatting

Nix files are formatted with `nixfmt`. Lists wrapped in
`# keep-sorted start` / `# keep-sorted end` comments are also sorted by
[keep-sorted](https://github.com/google/keep-sorted), which keeps the host
module lists alphabetical without reordering the rest of the file.

```sh
nix fmt            # keep-sorted + nixfmt over all Nix files
nix flake check    # includes a keep-sorted --mode=lint check
```

`nix fmt` skips the generated `hardware-configuration.nix` files. To keep a
new list sorted automatically, wrap its entries in the same markers. For a
plain list, keep it contiguous: blank lines and section headers inside a block
are moved around by the sorter (the flake `inputs` block uses
`block=yes newline_separated=yes` to allow blank lines between entries).

## Common commands

```sh
sudo nixos-rebuild switch --flake .#nixos
sudo nixos-rebuild switch --flake .#server
nh os switch .#nixos
deploy .#server
nix flake check
```
