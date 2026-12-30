# Scaffolds hosts/<name>/ in this repo from the machine facts recorded by the
# installer ISO on a freshly bootstrapped host.
#
#   nix run .#new-host -- root@<target-ip>

set -euo pipefail

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }

[ "$#" -eq 1 ] || die "usage: nix run .#new-host -- [root@]<target-ip>"

target="$1"
case "$target" in
  *@*)
    ssh_target="$target"
    ssh_host="${target#*@}"
    ;;
  *)
    ssh_target="root@$target"
    ssh_host="$target"
    ;;
esac
[[ "$ssh_host" =~ ^[A-Za-z0-9._:-]+$ ]] \
  || die "invalid target hostname/IP: '$ssh_host'"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" \
  || die "run this from inside the nixos repo (not a git checkout)"

info "reading machine facts from $ssh_target..."
facts="$(ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new "$ssh_target" \
  'cat /etc/nixos-installer/facts.json')" \
  || die "could not read /etc/nixos-installer/facts.json from $ssh_target (is it booted into the bootstrap system? are your SSH keys authorized?)"

fact() { printf '%s' "$facts" | jq -r "$1"; }

hostname="$(fact .hostname)"
form="$(fact .form)"
timezone="$(fact .timezone)"
keyboard="$(fact .keyboard)"
profile="$(fact .profile)"
state_version="$(fact .stateVersion)"
disk="$(fact .disk)"
swap_size="$(fact .swapSize)"

[[ "$hostname" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]] \
  || die "invalid hostname in facts.json: '$hostname'"
[[ "$profile" =~ ^(minimal|desktop|workstation)$ ]] \
  || die "invalid profile in facts.json: '$profile'"
[ -n "$disk" ] || die "missing disk in facts.json"

host_dir="$repo_root/hosts/$hostname"
if [ -e "$host_dir" ]; then
  die "hosts/$hostname already exists; delete it or reinstall with another hostname"
fi

hardware_imports="$(printf '%s' "$facts" \
  | jq -r '.hardware | map("    ../../modules/hardware/\(.).nix") | join("\n")')"

info "creating hosts/$hostname (profile: $profile, deploy host: $ssh_host)..."
mkdir -p "$host_dir"

cat > "$host_dir/default.nix" <<'NIX'
{
  ...
}:
{
  imports = [
    ./configuration.nix
    ./disks.nix
    ./hardware.nix
    ./modules.nix
  ];
}
NIX

cat > "$host_dir/hardware.nix" <<NIX
{ ... }:
{
  imports = [
$hardware_imports
  ];
}
NIX

swap_line=""
if [ -n "$swap_size" ]; then
  swap_line="
      swapSize = \"$swap_size\";"
fi
cat > "$host_dir/disks.nix" <<NIX
{ ... }:
{
  imports = [
    (import ../../lib/disko-layout.nix {
      device = "$disk";$swap_line
    })
  ];
}
NIX

cat > "$host_dir/configuration.nix" <<NIX
{
  ...
}:
{
  system.stateVersion = "$state_version";

  time.timeZone = "$timezone";

  services.xserver.xkb.layout = "$keyboard";
}
NIX

cat > "$host_dir/modules.nix" <<NIX
{
  imports = [
    ../../modules/profiles/$profile.nix
  ];
}
NIX

cat > "$host_dir/meta.nix" <<NIX
{
  system = "x86_64-linux";

  deploy = {
    enable = true;
    hostname = "$ssh_host";
    sshUser = "root";
  };
}
NIX

info "committing hosts/$hostname so the flake sees it..."
git -C "$repo_root" add "hosts/$hostname"
git -C "$repo_root" -c user.name=new-host -c user.email=new-host@localhost \
  -c commit.gpgsign=false commit -m "add $hostname via installer" -- "hosts/$hostname"

printf '\n'
info "Created hosts/$hostname ($form, profile: $profile)."
info "Next:"
printf '  1. Review hosts/%s/modules.nix and add any extra optional modules.\n' "$hostname"
printf '  2. deploy .#%s\n' "$hostname"
