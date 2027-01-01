# Scaffolds hosts/<name>/ in this repo from the machine facts recorded by the
# installer ISO on a freshly bootstrapped host.
#
#   nix run .#new-host -- root@<hostname-or-tailscale-ip>

set -euo pipefail

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
info() { printf '==> %s\n' "$*"; }

[ "$#" -eq 1 ] || die "usage: nix run .#new-host -- [root@]<hostname-or-tailscale-ip>"

target="$1"
case "$target" in
  *@*)
    ssh_user="${target%@*}"
    ssh_host="${target#*@}"
    ;;
  *)
    ssh_user="root"
    ssh_host="$target"
    ;;
esac
[[ "$ssh_user" =~ ^[A-Za-z0-9._-]+$ ]] \
  || die "invalid SSH user: '$ssh_user'"
[[ "$ssh_host" =~ ^[A-Za-z0-9._:-]+$ ]] \
  || die "invalid target hostname/IP: '$ssh_host'"

# The target lands in meta.nix (deploy.hostname) verbatim, so pass the
# MagicDNS hostname (or an IP if you prefer) to reach the host from anywhere.
deploy_host="$ssh_host"
ssh_target="$ssh_user@$ssh_host"

repo_root="$(git rev-parse --show-toplevel 2>/dev/null)" \
  || die "run this from inside the nixos repo (not a git checkout)"

# The scaffold commit must use this repo/workstation's own git identity and
# signing policy — no synthetic identity, no gpgsign override. Fail early
# (before creating anything) if the workstation has none configured.
git -C "$repo_root" config user.name >/dev/null \
  || die "git user.name is not set on this workstation; set it before scaffolding"
git -C "$repo_root" config user.email >/dev/null \
  || die "git user.email is not set on this workstation; set it before scaffolding"

info "reading machine facts from $ssh_target..."
facts="$(ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new "$ssh_target" \
  'cat /etc/nixos-installer/facts.json')" \
  || die "could not read /etc/nixos-installer/facts.json from $ssh_target (is it booted into the bootstrap system? are your SSH keys authorized?)"

# facts.json fields are interpolated into generated .nix files below, so
# every field is type- and charset-checked (mirroring install.sh's prompt
# validation) before it can reach a heredoc. A value containing '"', '$',
# '{' or similar must never survive into hosts/<name>/*.nix.
printf '%s' "$facts" | jq -e . >/dev/null 2>&1 \
  || die "facts.json from $ssh_target is not valid JSON"
printf '%s' "$facts" | jq -e '
  (.hostname | type == "string") and (.form | type == "string")
  and (.timezone | type == "string") and (.keyboard | type == "string")
  and (.profile | type == "string") and (.stateVersion | type == "string")
  and (.disk | type == "string") and (.swapSize | type == "string")
  and (.hardware | type == "array") and (.hardware | all(type == "string"))
  and ((.userPubkey // "") | type == "string")
' >/dev/null \
  || die "facts.json from $ssh_target is missing fields or has non-string field types"

fact() { printf '%s' "$facts" | jq -r "$1"; }

hostname="$(fact .hostname)"
form="$(fact .form)"
timezone="$(fact .timezone)"
keyboard="$(fact .keyboard)"
profile="$(fact .profile)"
state_version="$(fact .stateVersion)"
disk="$(fact .disk)"
swap_size="$(fact .swapSize)"
user_pubkey="$(fact '.userPubkey // ""')"

[[ "$hostname" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]] \
  || die "invalid hostname in facts.json: '$hostname'"
case "$form" in
  laptop|desktop) ;;
  *) die "invalid form in facts.json: '$form'" ;;
esac
[[ "$timezone" =~ ^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$ ]] \
  || die "invalid timezone in facts.json: '$timezone'"
[[ "$keyboard" =~ ^[A-Za-z0-9,_-]+$ ]] \
  || die "invalid keyboard layout in facts.json: '$keyboard'"
[[ "$state_version" =~ ^[0-9]+\.[0-9]+$ ]] \
  || die "invalid stateVersion in facts.json: '$state_version'"
case "$(printf '%s' "$profile" | tr '[:upper:]' '[:lower:]')" in
  minimal) profile="minimal" ;;
  desktop) profile="desktop" ;;
  workstation) profile="workstation" ;;
  roboticslaptop) profile="roboticsLaptop" ;;
  *) die "invalid profile in facts.json: '$profile'" ;;
esac
[[ "$disk" =~ ^/dev/[A-Za-z0-9._/-]+$ ]] \
  || die "invalid disk in facts.json: '$disk'"
case "$disk" in
  *loop*|*ram*|*sr[0-9]*|*dm-*) die "refusing disk from facts.json: $disk" ;;
esac
# Empty means no swap (desktop); installer only ever emits "<n>G".
[[ -z "$swap_size" || "$swap_size" =~ ^[0-9]+[KMGT]$ ]] \
  || die "invalid swapSize in facts.json: '$swap_size'"
while IFS= read -r hw; do
  [[ "$hw" =~ ^[a-z0-9][a-z0-9-]*$ ]] \
    || die "invalid hardware module in facts.json: '$hw'"
  [ -f "$repo_root/modules/hardware/$hw.nix" ] \
    || die "unknown hardware module in facts.json: '$hw' (no modules/hardware/$hw.nix)"
done < <(printf '%s' "$facts" | jq -r '.hardware[]')

# Empty when the installer skipped key generation (headless servers);
# otherwise it is interpolated into modules/global/ssh.nix below.
if [ -n "$user_pubkey" ]; then
  [[ "$user_pubkey" =~ ^ssh-ed25519\ [A-Za-z0-9+/=]+(\ [A-Za-z0-9@._+-]+)?$ ]] \
    || die "invalid userPubkey in facts.json: '$user_pubkey'"
fi

host_dir="$repo_root/hosts/$hostname"
if [ -e "$host_dir" ]; then
  die "hosts/$hostname already exists; delete it or reinstall with another hostname"
fi

hardware_imports="$(printf '%s' "$facts" \
  | jq -r '.hardware | map("    ../../modules/hardware/\(.).nix") | join("\n")')"

info "creating hosts/$hostname (profile: $profile, deploy host: $deploy_host)..."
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
    hostname = "$deploy_host";
    sshUser = "$ssh_user";
  };
}
NIX

info "committing hosts/$hostname so the flake sees it..."
commit_paths=("hosts/$hostname")

ssh_nix="$repo_root/modules/global/ssh.nix"
if [ -n "$user_pubkey" ]; then
  [ -f "$ssh_nix" ] || die "missing $ssh_nix; cannot register the new host's SSH key"
  key_bits="$(printf '%s' "$user_pubkey" | awk '{ print $1 " " $2 }')"
  if grep -qF "$key_bits" "$ssh_nix"; then
    info "SSH key for $hostname is already trusted in modules/global/ssh.nix"
  else
    info "adding $hostname's SSH public key to modules/global/ssh.nix..."
    tmp="$(mktemp "$ssh_nix.XXXXXX")"
    awk -v line="    \"$user_pubkey\" # $hostname" '
      /keys = \[/ { inkeys = 1 }
      inkeys && $0 == "  ];" { print line; inkeys = 0 }
      { print }
    ' "$ssh_nix" > "$tmp"
    grep -qF "$key_bits" "$tmp" \
      || { rm -f "$tmp"; die "could not locate the keys list in modules/global/ssh.nix"; }
    mv "$tmp" "$ssh_nix"
    commit_paths+=("modules/global/ssh.nix")
  fi
fi

git -C "$repo_root" add "${commit_paths[@]}"
git -C "$repo_root" commit -m "add $hostname via installer" -- "${commit_paths[@]}"

printf '\n'
info "Created hosts/$hostname ($form, profile: $profile)."
info "Next:"
printf '  1. Review hosts/%s/modules.nix and add any extra optional modules.\n' "$hostname"
if [ -n "$user_pubkey" ]; then
  printf '  2. deploy .#%s (its SSH key is now trusted in modules/global/ssh.nix).\n' "$hostname"
else
  printf '  2. deploy .#%s\n' "$hostname"
fi
