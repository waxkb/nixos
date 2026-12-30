# Returns a NixOS module that wires a host into the shared disk layout.
#
# Hosts import this from hosts/<name>/disks.nix:
#   imports = [ (import ../../lib/disko-layout.nix { device = "/dev/nvme0n1"; swapSize = "16G"; }) ];
{
  device ? "/dev/sda",
  swapSize ? "",
}:
{ lib, inputs, ... }:
{
  imports = [ inputs.disko.nixosModules.disko ];

  disko.devices = import ./disko-devices.nix { inherit lib device swapSize; };

  # Mount by filesystem label rather than disko's by-partlabel default: the
  # bootstrap image baked into the ISO is generic and mounts the same labels,
  # and existing hosts already boot from them.
  fileSystems."/" = lib.mkForce {
    device = "/dev/disk/by-label/nixos";
    fsType = "bcachefs";
  };

  fileSystems."/boot" = lib.mkForce {
    device = "/dev/disk/by-label/boot";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
      "noatime"
    ];
  };
}
// lib.optionalAttrs (swapSize != "") {
  swapDevices = lib.mkForce [
    {
      label = "swap";
    }
  ];
}
