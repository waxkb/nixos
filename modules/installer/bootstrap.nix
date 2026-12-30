# Minimal bootstrap system installed by the live ISO before the first
# deploy-rs deploy. It only needs to boot, bring up the network and accept
# root SSH key logins; the real host configuration arrives via `deploy`.
{ pkgs, ... }:
{
  imports = [ ../global ];

  networking.hostName = "nixos-bootstrap";

  system.stateVersion = "26.11";

  # The installer partitions disks into these filesystem labels (see
  # lib/disko-devices.nix); the bootstrap image is prebuilt and shared by
  # every machine, so it cannot know the device paths.
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "bcachefs";
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
      "noatime"
    ];
  };

  # First-boot tailnet join for this prebuilt bootstrap only: the deployed
  # host configuration gets Tailscale from modules/global and does not need
  # this interactive join unit. A timer (not wantedBy multi-user.target) keeps
  # boot/getty from ever blocking on the network or on login approval.
  systemd.timers.tailscale-join = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "10s";
      Unit = "tailscale-join.service";
    };
  };

  systemd.services.tailscale-join = {
    after = [
      "NetworkManager.service"
      "tailscaled.service"
    ];
    wants = [ "tailscaled.service" ];
    path = [
      pkgs.bash
      pkgs.coreutils
      pkgs.jq
      pkgs.tailscale
    ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      TimeoutStartSec = "infinity";
      StandardOutput = "journal+console";
      StandardError = "journal+console";
    };
    script = ''
      set -eu

      host="$(jq -r '.hostname // empty' /etc/nixos-installer/facts.json 2>/dev/null || true)"
      [ -n "$host" ] || host="nixos-bootstrap"

      ip="$(tailscale ip -4 2>/dev/null || true)"
      if [ -n "$ip" ]; then
        printf '[tailscale-join] already joined, Tailscale IP: %s\n' "$ip"
        printf '[tailscale-join] next on your workstation: nix run .#new-host -- root@%s\n' "$ip"
        exit 0
      fi

      while :; do
        printf '[tailscale-join] joining tailnet as %s — open the login URL below on your phone/laptop\n' "$host"
        if timeout 600 tailscale up --hostname="$host"; then
          break
        fi
        printf '[tailscale-join] tailscale up did not complete; retrying in 15s\n'
        sleep 15
      done

      ip="$(tailscale ip -4)"
      printf '[tailscale-join] Tailscale IP: %s\n' "$ip"
      printf '[tailscale-join] next on your workstation: nix run .#new-host -- root@%s\n' "$ip"
    '';
  };
}
