#!/usr/bin/env bash
# NixOS first-install script for the waxkb/nixos flake.
#
# Run as root inside the custom installer ISO:
#   sudo bash /etc/nixos-installer/install.sh
#
# The installer:
#   1. Prompts for system information (hostname, form factor, timezone,
#      keyboard layout, profile, passwords, target disk) with detected
#      defaults.
#   2. Detects CPU/GPU vendors and Apple hardware and records them as machine
#      facts on the target (/etc/nixos-installer/facts.json).
#   3. Partitions and formats the disk with the shared disko layout.
#   4. Installs a prebuilt minimal bootstrap NixOS from the ISO's store
#      (nothing is compiled on the target), sets passwords, optionally
#      generates an ed25519 SSH key for max on the target (prompted; say no
#      for headless servers), and copies Wi-Fi profiles + dotfiles onto the
#      target.
#
# The user's public key (if generated) is recorded in facts.json; the
# workstation-side `new-host` helper adds it to the trusted keys list in
# modules/global/ssh.nix.
#
# After rebooting into the bootstrap system, log in on its console and join
# the tailnet with the `tailscale up ... --qr` command printed at first boot,
# then run from a
# workstation:
#   nix run .#new-host -- root@<hostname-or-tailscale-ip>
#   deploy .#<hostname>

set -euo pipefail

readonly DOTFILES_URL="${DOTFILES_URL:-https://github.com/waxkb/dotfiles.git}"
readonly STOW_PKGS="niri foot noctalia tofi starship git gita matugen yazi broot mime hypr scripts"
readonly STATE_FALLBACK="26.11"

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
info() { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}
need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "required tool '$1' not found in the ISO"
}

ask() { # $1=prompt $2=var_name $3=default(optional)
  local prompt="$1" var="$2" def="${3:-}" ans
  if [ -n "$def" ]; then
    printf '%s [%s]: ' "$prompt" "$def"
  else
    printf '%s: ' "$prompt"
  fi
  IFS= read -r ans || die "input aborted"
  ans="$(trim "$ans")"
  if [ -z "$ans" ] && [ -n "$def" ]; then ans="$def"; fi
  printf -v "$var" '%s' "$ans"
}

ask_yn() { # $1=prompt $2=default (y/n/yes/no)
  local prompt="$1" def="${2:-n}" ans
  case "$def" in
    yes|Y|y) def=y ;;
    *) def=n ;;
  esac
  while true; do
    if [ "$def" = y ]; then
      printf '%s [Y/n]: ' "$prompt"
    else
      printf '%s [y/N]: ' "$prompt"
    fi
    IFS= read -r ans || die "input aborted"
    ans="$(trim "$ans")"
    ans="${ans:-$def}"
    case "$ans" in
      y|Y|yes|YES|Yes) return 0 ;;
      n|N|no|NO|No) return 1 ;;
      *) printf 'answer y or n\n' ;;
    esac
  done
}

ask_secret() { # $1=prompt $2=var_name (hidden, confirmed, non-empty)
  local prompt="$1" var="$2" a b
  while true; do
    printf '%s: ' "$prompt"
    IFS= read -rs a || die "input aborted"
    printf '\n'
    [ -n "$a" ] || { printf 'password must not be empty\n'; continue; }
    printf '%s (confirm): ' "$prompt"
    IFS= read -rs b || die "input aborted"
    printf '\n'
    if [ "$a" = "$b" ]; then
      printf -v "$var" '%s' "$a"
      return
    fi
    printf 'passwords do not match, try again\n'
  done
}

hash_pw() { # $1=password; prints $6$ SHA-512 crypt hash
  local pw="$1" salt
  salt="$(head -c 256 /dev/urandom | tr -dc 'a-zA-Z0-9./' | cut -c1-16)"
  if command -v mkpasswd >/dev/null 2>&1; then
    mkpasswd -m sha-512 -S "$salt" "$pw"
  elif command -v openssl >/dev/null 2>&1; then
    openssl passwd -6 -salt "$salt" "$pw"
  else
    die "neither mkpasswd (whois) nor openssl found; rebuild the ISO from ~/nixos"
  fi
}

chown_as_max() { # $1=path on the target; best effort
  chown -R 1000:100 "$1" 2>/dev/null || \
    chown -R 1000:users "$1" 2>/dev/null || true
}

detect_form() {
  local chassis=""
  if compgen -G '/sys/class/power_supply/BAT*' >/dev/null 2>&1; then
    printf 'laptop'
    return
  fi
  if command -v dmidecode >/dev/null 2>&1; then
    chassis="$(dmidecode -s chassis-type 2>/dev/null | tr '[:upper:]' '[:lower:]' || true)"
    case "$chassis" in
      *notebook*|*laptop*|*portable*|*sub-notebook*|*convertible*|*detachable*)
        printf 'laptop'
        return
        ;;
    esac
  fi
  chassis="$(cat /sys/class/dmi/id/chassis_type 2>/dev/null || true)"
  case "$chassis" in
    8|9|10|14) printf 'laptop' ;;
    *) printf 'desktop' ;;
  esac
}

detect_cpu() {
  local cpuinfo intel=0 amd=0
  cpuinfo="$(cat /proc/cpuinfo 2>/dev/null || true)"
  if grep -qi genuineintel <<<"$cpuinfo"; then intel=1; fi
  if grep -qi authenticamd <<<"$cpuinfo"; then amd=1; fi
  if (( intel && amd )); then
    printf 'both'
  elif (( intel )); then
    printf 'intel'
  elif (( amd )); then
    printf 'amd'
  else
    printf 'both'
  fi
}

HAVE_NVIDIA=0
HAVE_AMD=0
HAVE_INTEL=0
# Match PCI vendor IDs rather than driver words: "VGA compatible controller"
# contains "ati" and used to enable gpu-amd on every machine with a VGA output.
detect_gpus() {
  GPU_PCI="$(lspci -nn 2>/dev/null | grep -iE 'vga|3d|display' || true)"
  case "$GPU_PCI" in *"[10de:"*) HAVE_NVIDIA=1 ;; esac
  case "$GPU_PCI" in *"[1002:"*) HAVE_AMD=1 ;; esac
  case "$GPU_PCI" in *"[8086:"*) HAVE_INTEL=1 ;; esac
}

# Apple hardware (MacBookPro9,1 / 10,1 and friends) gets modules/hardware/
# macbook.nix plus the MacBook bootstrap variant with b43 Wi-Fi firmware.
IS_APPLE=0
APPLE_MODEL="unknown"
detect_apple() {
  local vendor product
  vendor="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || true)"
  product="$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)"
  APPLE_MODEL="${product:-unknown}"
  case "$vendor $product" in
    *Apple*|*MacBook*|*Macmini*|*iMac*|*MacPro*) IS_APPLE=1 ;;
  esac
}

(( $# == 0 )) || die "this installer takes no arguments (usage: sudo bash install.sh)"

# ---------- preconditions ----------
[ "$(id -u)" -eq 0 ] || die "run as root (sudo bash install.sh)"
[ -d /sys/firmware/efi ] || die "no UEFI detected (/sys/firmware/efi missing). BIOS installs are not supported"
for t in disko nix nixos-install nixos-enter readlink lsblk lspci mount umount \
         sgdisk sync stow git sed grep awk ssh-keygen; do
  need_cmd "$t"
done
command -v mkpasswd >/dev/null 2>&1 || command -v openssl >/dev/null 2>&1 \
  || die "need mkpasswd (whois) or openssl for password hashing; rebuild the ISO from ~/nixos"

detect_apple
if [ "$IS_APPLE" -eq 1 ]; then
  info "detected Apple hardware: $APPLE_MODEL"
fi

REPO_PATH="$(cat /etc/nixos-installer/repo-path 2>/dev/null || true)"
[ -n "$REPO_PATH" ] && [ -f "$REPO_PATH/modules/installer/disko-config.nix" ] \
  || die "the live ISO is missing its baked repo copy; rebuild it with 'nix build .#iso' from ~/nixos"

if [ "$IS_APPLE" -eq 1 ]; then
  BOOTSTRAP="$(cat /etc/nixos-installer/bootstrap-macbook)"
else
  BOOTSTRAP="$(cat /etc/nixos-installer/bootstrap-generic)"
fi
[ -n "$BOOTSTRAP" ] && [ -x "$BOOTSTRAP/init" ] \
  || die "the live ISO is missing its prebuilt bootstrap closure; rebuild it"

info "checking network (only needed for cloning dotfiles)..."
if ! getent hosts github.com >/dev/null 2>&1; then
  warn "cannot resolve github.com; use nmcli to join Wi-Fi if the dotfiles clone fails"
  if [ "$IS_APPLE" -eq 1 ]; then
    warn "MacBook Wi-Fi uses b43: allow ~10s after boot for firmware load, then nmcli device wifi list / nmcli device wifi connect <ssid> password <pw>"
  fi
fi

# ---------- system information ----------
info "system information"

HOSTNAME=""
while true; do
  ask "hostname for the new machine (hosts/<name>)" HOSTNAME
  if [[ "$HOSTNAME" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]]; then break; fi
  printf 'invalid hostname: use lowercase letters, digits, dashes (max 63 chars)\n'
done

DETECTED_FORM="$(detect_form)"
FORM=""
while true; do
  ask "is this a laptop or a desktop? (laptop adds swap + power stack)" FORM "$DETECTED_FORM"
  FORM="$(printf '%s' "$FORM" | tr '[:upper:]' '[:lower:]')"
  case "$FORM" in laptop|desktop) break ;; *) printf "answer 'laptop' or 'desktop'\n" ;; esac
done
IS_LAPTOP=0
[ "$FORM" = "laptop" ] && IS_LAPTOP=1

TIMEZONE=""
while true; do
  ask "timezone" TIMEZONE "America/Los_Angeles"
  [[ "$TIMEZONE" =~ ^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$ ]] && break
  printf 'invalid timezone (expected e.g. America/Los_Angeles)\n'
done
if [ -d /etc/zoneinfo ] && [ ! -e "/etc/zoneinfo/$TIMEZONE" ]; then
  warn "timezone '$TIMEZONE' not found in /etc/zoneinfo; keeping it anyway"
fi

KEYBOARD=""
while true; do
  ask "X11 keyboard layout" KEYBOARD "us"
  [[ "$KEYBOARD" =~ ^[a-zA-Z0-9,_-]+$ ]] && break
  printf 'invalid keyboard layout\n'
done

PROFILE=""
while true; do
  ask "profile (minimal, desktop, workstation, roboticsLaptop)" PROFILE "desktop"
  case "$(printf '%s' "$PROFILE" | tr '[:upper:]' '[:lower:]')" in
    minimal) PROFILE="minimal"; break ;;
    desktop) PROFILE="desktop"; break ;;
    workstation) PROFILE="workstation"; break ;;
    roboticslaptop) PROFILE="roboticsLaptop"; break ;;
    *) printf "answer 'minimal', 'desktop', 'workstation' or 'roboticsLaptop'\n" ;;
  esac
done

ROOT_PW=""
USER_PW=""
ask_secret "password for root" ROOT_PW
ask_secret "password for user max" USER_PW

# ---------- disk selection ----------
info "disk selection"
CANDIDATES=()
while read -r dev dtype; do
  [ "$dtype" = "disk" ] || continue
  case "$dev" in
    /dev/loop*|/dev/ram*|/dev/fd*|/dev/sr*|/dev/dm-*) continue ;;
  esac
  # Never offer the medium we are booted from (or any mounted disk) as a
  # wipe target.
  if lsblk -nr -o MOUNTPOINTS,FSTYPE,LABEL "$dev" 2>/dev/null \
    | grep -qE '^[^[:space:]]|iso9660|nixos-minimal'; then
    continue
  fi
  CANDIDATES+=("$dev")
done < <(lsblk -dnr -o PATH,TYPE 2>/dev/null || lsblk -dnr -o NAME,TYPE 2>/dev/null | sed 's|^|/dev/|')
[ "${#CANDIDATES[@]}" -gt 0 ] || die "no candidate disks found (lsblk showed nothing usable)"

printf 'candidate disks:\n'
for idx in "${!CANDIDATES[@]}"; do
  printf '  %d) %s  [%s]\n' "$((idx + 1))" "${CANDIDATES[idx]}" \
    "$(lsblk -dnr -o SIZE,MODEL "${CANDIDATES[idx]}" 2>/dev/null | tr -s ' ' | tr '\n' ' ')"
done
printf '\n'

DISK=""
while true; do
  pick=""
  ask "target disk to WIPE: number from the list, or a full /dev/... path (q to abort)" pick
  case "$pick" in
    q|Q|quit|abort|exit) die "aborted (nothing was touched)" ;;
  esac
  if [[ "$pick" =~ ^[0-9]+$ ]]; then
    num=$((10#$pick))
    if (( num >= 1 && num <= ${#CANDIDATES[@]} )); then
      DISK="${CANDIDATES[$((num - 1))]}"
      break
    fi
  elif [[ "$pick" == /dev/* ]] && [ -b "$pick" ]; then
    DISK="$pick"
    printf '%s\n' "${CANDIDATES[@]}" | grep -qxF "$DISK" \
      || warn "$DISK was not in the detected list, but it is a block device; continuing"
    break
  fi
  printf "'%s' is neither a menu number nor an existing block device.\n" "$pick"
done
case "$DISK" in
  *loop*|*ram*|*sr[0-9]*|*dm-*) die "refusing to install onto $DISK" ;;
esac
[[ "$DISK" =~ ^/dev/[A-Za-z0-9._/-]+$ ]] || die "unsupported disk path: $DISK"

info "current layout of $DISK:"
lsblk "$DISK" || true
sgdisk -p "$DISK" 2>/dev/null || true
printf '\nALL DATA ON %s WILL BE DESTROYED. No encryption, UEFI only.\n' "$DISK"
CONFIRM=""
ask "type the disk path again to confirm the wipe ($DISK)" CONFIRM
[ "$CONFIRM" = "$DISK" ] || die "confirmation mismatch, aborting (nothing was touched)"

# ---------- hardware detection ----------
CPU_VENDOR="$(detect_cpu)"
detect_gpus
info "detected CPU: $CPU_VENDOR"
info "detected GPUs: nvidia=$HAVE_NVIDIA amd=$HAVE_AMD intel=$HAVE_INTEL"
if (( ! HAVE_NVIDIA && ! HAVE_AMD && ! HAVE_INTEL )); then
  warn "no known GPU detected (VM/unknown?) - continuing with generic modesetting only"
fi

SWAP_GIB=0
SWAP_SIZE=""
if [ "$IS_LAPTOP" -eq 1 ]; then
  MEM_KB="$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null || true)"
  MEM_KB="${MEM_KB:-0}"
  SWAP_GIB=$(( (MEM_KB + 1048575) / 1048576 ))
  [ "$SWAP_GIB" -lt 1 ] && SWAP_GIB=1
  [ "$SWAP_GIB" -gt 16 ] && SWAP_GIB=16
  SWAP_SIZE="${SWAP_GIB}G"
  info "laptop swap size: ${SWAP_SIZE} (RAM size, capped at 16G)"
fi

HARDWARE_MODULES=()
case "$CPU_VENDOR" in
  intel) HARDWARE_MODULES+=("cpu-intel") ;;
  amd) HARDWARE_MODULES+=("cpu-amd") ;;
  both) HARDWARE_MODULES+=("cpu-intel" "cpu-amd") ;;
esac
# Apple dual-GPU Macs drive the panel from Intel and their Kepler dGPU
# (mid-2012 GT 650M) is unsupported by the open NVIDIA module; macbook.nix
# blacklists nouveau/nvidia instead of pulling in gpu-nvidia.
if (( HAVE_NVIDIA )) && [ "$IS_APPLE" -eq 1 ] && (( HAVE_INTEL )); then
  warn "Apple dual-GPU machine: skipping gpu-nvidia, using Intel graphics only"
elif (( HAVE_NVIDIA )); then
  HARDWARE_MODULES+=("gpu-nvidia")
fi
(( HAVE_AMD )) && HARDWARE_MODULES+=("gpu-amd")
(( HAVE_INTEL )) && HARDWARE_MODULES+=("gpu-intel")
(( IS_LAPTOP )) && HARDWARE_MODULES+=("laptop")
(( IS_APPLE )) && HARDWARE_MODULES+=("macbook")

printf '\n'
info "summary"
printf '  host:     %s\n' "$HOSTNAME"
printf '  form:     %s\n' "$FORM"
printf '  profile:  %s\n' "$PROFILE"
printf '  disk:     %s\n' "$DISK"
printf '  cpu:      %s\n' "$CPU_VENDOR"
printf '  gpus:     nvidia=%s amd=%s intel=%s\n' "$HAVE_NVIDIA" "$HAVE_AMD" "$HAVE_INTEL"
if [ "$IS_APPLE" -eq 1 ]; then
  printf '  apple:    %s\n' "$APPLE_MODEL"
fi
printf '  timezone: %s\n' "$TIMEZONE"
printf '  keyboard: %s\n' "$KEYBOARD"
printf '  hardware: %s\n' "${HARDWARE_MODULES[*]:-none}"

GO=""
ask "proceed with WIPE + INSTALL? type YES" GO
[ "$GO" = "YES" ] || die "aborted (nothing was touched)"

# ---------- partition / format / mount with disko ----------
info "partitioning, formatting and mounting $DISK with disko..."
swapoff -a || true
umount -R /mnt 2>/dev/null || true
disko --mode destroy,format,mount --yes-wipe-all-disks --root-mountpoint /mnt \
  --argstr device "$DISK" --argstr swapSize "$SWAP_SIZE" \
  "$REPO_PATH/modules/installer/disko-config.nix"
lsblk "$DISK"

# ---------- install the prebuilt bootstrap ----------
info "copying the prebuilt bootstrap closure onto $DISK..."
mkdir -p /mnt/nix/store /mnt/var /mnt/nix/var/nix/profiles
nix copy --no-check-sigs --to "local?root=/mnt" "$BOOTSTRAP"

info "installing the minimal bootstrap system (prebuilt, no local build)..."
nixos-install --system "$BOOTSTRAP" --root /mnt --no-root-passwd --no-channel-copy --show-trace

# ---------- passwords ----------
info "setting passwords..."
ROOT_HASH="$(hash_pw "$ROOT_PW")"
USER_HASH="$(hash_pw "$USER_PW")"
ROOT_PW=""
USER_PW=""
[ -n "$ROOT_HASH" ] && [ -n "$USER_HASH" ] || die "password hashing failed"
PW_FILE="/mnt/tmp/.installer-pw"
mkdir -p /mnt/tmp
printf 'root:%s\nmax:%s\n' "$ROOT_HASH" "$USER_HASH" > "$PW_FILE"
chmod 600 "$PW_FILE"
if ! nixos-enter --root /mnt --silent -c \
    "/nix/var/nix/profiles/system/sw/bin/chpasswd -e < /tmp/.installer-pw"; then
  warn "could not set passwords automatically; run 'passwd' and 'passwd max' after first boot"
fi
rm -f "$PW_FILE"

# ---------- user SSH key ----------
USER_PUBKEY=""
if ask_yn "generate a new ed25519 SSH key for max on this machine? (say no for headless servers you only SSH into)" y; then
  info "generating ed25519 SSH key for max..."
  install -d -m 0755 /mnt/home/max
  install -d -m 0700 /mnt/home/max/.ssh
  rm -f /mnt/home/max/.ssh/id_ed25519 /mnt/home/max/.ssh/id_ed25519.pub
  ssh-keygen -t ed25519 -N "" -C "maxwellr2028@gmail.com" \
    -f /mnt/home/max/.ssh/id_ed25519 >/dev/null
  chmod 600 /mnt/home/max/.ssh/id_ed25519
  chmod 644 /mnt/home/max/.ssh/id_ed25519.pub
  chown_as_max /mnt/home/max/.ssh
  USER_PUBKEY="$(cat /mnt/home/max/.ssh/id_ed25519.pub)"
  # The pubkey is interpolated into facts.json below, so reject anything
  # unexpected before it can reach the JSON (or, later, the repo).
  [[ "$USER_PUBKEY" =~ ^ssh-ed25519\ [A-Za-z0-9+/=]+(\ [A-Za-z0-9@._+-]+)?$ ]] \
    || die "ssh-keygen produced an unexpected public key: $USER_PUBKEY"
else
  info "skipping SSH key generation (no private key for max on this host)"
fi

# ---------- stateVersion for the generated host ----------
STATEVER="$(nixos-version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+' | head -1 || true)"
if ! [[ "$STATEVER" =~ ^[0-9]+\.[0-9]+$ ]]; then STATEVER="$STATE_FALLBACK"; fi
info "using system.stateVersion = \"$STATEVER\" for the generated host"

# ---------- machine facts consumed by `nix run .#new-host` ----------
info "recording machine facts in /etc/nixos-installer/facts.json..."
install -d -m 0755 /mnt/etc/nixos-installer
{
  printf '{\n'
  printf '  "hostname": "%s",\n' "$HOSTNAME"
  printf '  "form": "%s",\n' "$FORM"
  printf '  "timezone": "%s",\n' "$TIMEZONE"
  printf '  "keyboard": "%s",\n' "$KEYBOARD"
  printf '  "profile": "%s",\n' "$PROFILE"
  printf '  "stateVersion": "%s",\n' "$STATEVER"
  printf '  "disk": "%s",\n' "$DISK"
  printf '  "swapSize": "%s",\n' "$SWAP_SIZE"
  printf '  "hardware": ['
  for i in "${!HARDWARE_MODULES[@]}"; do
    [ "$i" -gt 0 ] && printf ', '
    printf '"%s"' "${HARDWARE_MODULES[$i]}"
  done
  printf '],\n'
  printf '  "userPubkey": "%s"\n' "$USER_PUBKEY"
  printf '}\n'
} > /mnt/etc/nixos-installer/facts.json
chmod 0644 /mnt/etc/nixos-installer/facts.json

# ---------- NetworkManager profiles (Wi-Fi) ----------
if compgen -G '/etc/NetworkManager/system-connections/*' >/dev/null 2>&1; then
  info "copying NetworkManager connection profiles to the target..."
  install -d -m 0700 /mnt/etc/NetworkManager/system-connections
  copied=0
  for f in /etc/NetworkManager/system-connections/*; do
    [ -f "$f" ] || continue
    install -m 0600 -o root -g root "$f" \
      "/mnt/etc/NetworkManager/system-connections/$(basename "$f")"
    copied=$((copied + 1))
  done
  [ "$copied" -gt 0 ] || warn "no NetworkManager profiles copied; target will need network setup"
fi

# ---------- dotfiles ----------
info "cloning dotfiles..."
mkdir -p /mnt/home/max
if [ -e /mnt/home/max/dotfiles ] && [ ! -L /mnt/home/max/dotfiles ]; then
  rm -rf /mnt/home/max/dotfiles
fi
if git clone "$DOTFILES_URL" /mnt/home/max/dotfiles; then
  if [ "$PROFILE" = "minimal" ]; then
    warn "minimal profile: skipping dotfile stowing; on the host run: cd ~/dotfiles && stow $STOW_PKGS"
  elif stow -d /mnt/home/max/dotfiles -t /mnt/home/max $STOW_PKGS; then
    info "dotfiles stowed: ~/.config wired to ~/dotfiles"
  else
    warn "automatic stow failed; on the host run: cd ~/dotfiles && stow $STOW_PKGS"
  fi
  chown_as_max /mnt/home/max
else
  warn "dotfiles clone failed; on the host run: git clone $DOTFILES_URL ~/dotfiles && cd ~/dotfiles && stow $STOW_PKGS"
fi

# ---------- finish ----------
sync
info "unmounting target..."
swapoff -a || true
umount -R /mnt || warn "could not unmount everything under /mnt; unmount manually before rebooting"

printf '\n'
info "DONE. Installed bootstrap for '$HOSTNAME' ($FORM) onto $DISK."
info "Reboot, remove the ISO, log in on the target's console on first boot and"
info "join the tailnet with the 'tailscale up --hostname=$HOSTNAME --qr' command"
info "printed there (or run tailscale ip -4 afterwards to get its Tailscale IP)."
info "Then on your workstation run:"
info "  nix run .#new-host -- root@<hostname-or-tailscale-ip>"
info "  deploy .#${HOSTNAME}"
