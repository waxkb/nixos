# Minimal bootstrap system installed by the live ISO before the first
# deploy-rs deploy. It only needs to boot, bring up the network and accept
# root SSH key logins; the real host configuration arrives via `deploy`.
{ ... }:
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
}
