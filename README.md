# nixos

Personal NixOS flake. Hosts are discovered automatically, optional software
is one module per file under `modules/optional/`, and installation + updates
are driven from a workstation.

## Layout

```text
flake.nix                 # hosts, deploy.nodes, installer ISO, bootstrap systems, new-host
build.sh                  # nix build .#iso
installer/
  install.sh              # runs on the live ISO: partition + install bootstrap
  new-host.sh             # workstation helper: reads facts, scaffolds hosts/<name>/
hosts/<name>/
  default.nix             # imports configuration + disks + hardware + modules
  configuration.nix       # host identity, stateVersion, timezone, keyboard, extras
  disks.nix               # disko layout (device + swap size)
  hardware.nix            # cpu/gpu/laptop/macbook modules
  modules.nix             # profile + extra optional modules
  meta.nix                # architecture and deploy-rs settings
lib/
  disko-devices.nix       # single partition layout shared by hosts and installer
  disko-layout.nix        # NixOS glue: disko devices + by-label mounts
modules/
  global/                 # non-optional system base
  hardware/               # CPU/GPU/laptop/macbook modules (shared with the ISO)
  optional/               # everything that can be added or left out
  profiles/               # minimal, desktop, workstation, roboticsLaptop bundles
  installer/              # live ISO, generic + MacBook bootstrap, disko CLI config
```

A host is added or removed by creating/removing its directory; there is no
host list in `flake.nix`. Hostname defaults to the directory name.

## Profiles

New hosts pick one of four profiles in `modules/profiles/`:

- `minimal` — base system only (`modules/global`).
- `desktop` — shared GUI + CLI workstation stack for laptops and desktops.
- `workstation` — `desktop` plus the heavier extra tools.
- `roboticsLaptop` — window-manager/GUI stack only for the robotics laptop;
development stays on odin via rex.

Add anything else directly to the host's `modules.nix` by importing
`../../modules/optional/<name>.nix`. Modules can also declare their own
`imports` (e.g. `greetd` pulls in `niri`, which pulls in `desktop`).

## Installation (bootstrap + deploy-rs)

The old workflow compiled the full host configuration on the target machine.
Now the ISO only installs a tiny prebuilt bootstrap system (included in the
ISO store), and the real host config is pushed from the workstation:

1. Build and write the ISO (from this repo):

   ```sh
   ./build.sh                 # nix build .#iso, result/iso/*.iso
   ```

   The ISO includes bcachefs, b43 Wi-Fi firmware + modules for mid-2012
   MacBooks, the `install.sh` script, the shared disko layout, and two
   prebuilt bootstrap closures (generic UEFI and MacBook).

2. Boot the ISO on the target, connect to the network if it has no Ethernet
   (e.g. `nmcli device wifi connect <ssid> password <pw>`; on MacBooks allow
   ~10s after boot for b43 firmware), then run:

   ```sh
   sudo bash /etc/nixos-installer/install.sh
   ```

   It prompts for hostname, laptop/desktop, timezone, keyboard, profile,
   passwords, whether to generate a new ed25519 SSH key for `max` on the
   target (default yes; answer no for headless servers you only SSH into),
   and the target disk; detects CPU/GPU/Apple hardware; partitions
   and formats with disko (`lib/disko-devices.nix`); copies the bootstrap
   closure from the ISO and installs it with `nixos-install --system` (no
   local build); sets passwords; copies active NetworkManager Wi-Fi profiles
   and clones/stows dotfiles; and records machine facts in
   `/etc/nixos-installer/facts.json` (including the new key's public half as
   `userPubkey`, empty when key generation was skipped).

3. Reboot the target. It boots the bootstrap system: SSH with your existing
   root keys from `modules/global/ssh.nix`, no desktop, no heavy packages.
   On first boot (10s after boot) the `tailscale-join` timer prints — but does
   not run — the join command on the target's console:
   `tailscale up --hostname=<hostname from facts.json> --qr`. Log in on the
   console and run it yourself. Then get the Tailscale IP with
   `tailscale ip -4` (the unit also prints the IP and `new-host` command if you
   check `journalctl -u tailscale-join` after joining).

4. From your workstation in this repo, pull the facts into a new host:

   ```sh
   nix run .#new-host -- root@<hostname-or-tailscale-ip>
   ```

   Pass the MagicDNS hostname from step 3 (the short name or FQDN — it
   matches the hostname registered with `tailscale up --hostname=...`),
   or an IP (the `100.x.y.z` from the target's console, or a LAN IP if the
   workstation is on that LAN). Whatever you pass is used both for SSH and
   for `deploy.hostname` in `meta.nix`, so passing the hostname keeps later
   deploys working from anywhere as long as MagicDNS resolves it.
   It reads `/etc/nixos-installer/facts.json`, writes
   `hosts/<hostname>/{default,configuration,disks,hardware,modules,meta}.nix`,
   adds the host's public key (if any) to the trusted keys list in
   `modules/global/ssh.nix`, and commits them so the flake can see them.

5. Optionally edit `hosts/<hostname>/modules.nix`, then deploy:

   ```sh
   deploy .#<hostname>
   ```

   deploy-rs builds the full host configuration **on the workstation** and
   copies the closure to the target; the target only activates it. Later
   updates are just `deploy .#<hostname>`.

`meta.nix` may set `deploy.hostname` to override the deploy target; when it
is omitted, deploy-rs uses the host directory name (`deploy.nodes.<name>`'s
`hostname` defaults to `name`), which matches the host's Tailscale MagicDNS
hostname. Set it explicitly to a `100.x.y.z`/LAN IP or an FQDN (e.g.
`host.tailXXXX.ts.net`) if MagicDNS short names are not resolvable where you
deploy from. Hosts with `deploy.enable = false` are still usable via
`nixos-rebuild --flake`; only hosts with `deploy.enable = true` become
`deploy.nodes.<name>`.

## Secrets

Password hashes are no longer committed to `hosts/*/configuration.nix`. The
installer sets `root` and `max` passwords during install (`chpasswd` on the
target); NixOS's default mutable users leaves them alone on activation. Use
`passwd` / `passwd max` on the host to change them. SSH access is key-only via
`modules/global/ssh.nix`.

The installer may also generate a private ed25519 key for `max` on the target
(prompted, default yes). The private key stays on that machine
(`~/.ssh/id_ed25519`); only its public half is recorded in `facts.json` and
committed to `modules/global/ssh.nix` by `new-host`.

## deploy-rs

`hosts/<name>/meta.nix` controls deployment:

```nix
{
  system = "x86_64-linux";
  deploy = {
    enable = true;
    sshUser = "root";
  };
}
```

With `hostname` omitted, `deploy.nodes.<name>.hostname` falls back to the
host directory name, which resolves via Tailscale MagicDNS (`ssh root@hoenir`
style) when the host joined the tailnet with the matching
`tailscale up --hostname=<name>`. Add `hostname = "100.x.y.z";` (or an FQDN)
to override. `deploy.nodes` also passes `-o StrictHostKeyChecking=accept-new`
so the first deploy to a freshly bootstrapped host accepts its new SSH host
key — note that switching a node from an IP to a hostname means the first
deploy under the new name is a fresh trust-on-first-use entry in
`~/.ssh/known_hosts`.

## Formatting

Nix files are formatted with `nixfmt`. Lists wrapped in
`# keep-sorted start` / `# keep-sorted end` comments are also sorted by
[keep-sorted](https://github.com/google/keep-sorted), which keeps module lists
and flake inputs alphabetical.

```sh
nix fmt
nix flake check           # includes deployChecks and keep-sorted --mode=lint
```

## Common commands

```sh
./build.sh                                   # build installer ISO
nix run .#new-host -- root@<hostname-or-ip>  # scaffold a bootstrapped host
deploy .#<host>                              # deploy hosts with deploy.enable
sudo nixos-rebuild switch --flake .#<host>   # local/legacy rebuild
nh os switch .#<host>
nix flake check
```
