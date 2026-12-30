# Declarative disk layout shared by the installed hosts and the installer.
#
# The installer evaluates this through modules/installer/disko-config.nix to
# partition a fresh disk; installed hosts include it via lib/disko-layout.nix
# so disko and the NixOS configuration can never disagree about the layout.
{
  lib,
  device ? "/dev/sda",
  # Empty string means "no swap partition". Otherwise a size accepted by
  # sgdisk's negative offsets, e.g. "16G".
  swapSize ? "",
}:
let
  swapPartition =
    if swapSize != "" then
      {
        label = "swap";
        size = "100%";
        content = {
          type = "swap";
          extraArgs = [
            "-L"
            "swap"
          ];
        };
      }
    else
      { };

  nixosPartition = {
    label = "nixos";
    content = {
      type = "filesystem";
      format = "bcachefs";
      mountpoint = "/";
      mountOptions = [ "defaults" ];
      extraArgs = [
        "-f"
        "-L"
        "nixos"
      ];
    };
  }
  // (
    if swapSize != "" then
      {
        end = "-${swapSize}";
      }
    else
      {
        size = "100%";
      }
  );
in
{
  disk.main = {
    type = "disk";
    inherit device;
    content = {
      type = "gpt";
      partitions = {
        boot = {
          label = "boot";
          size = "1G";
          type = "EF00";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [
              "fmask=0077"
              "dmask=0077"
              "noatime"
            ];
            extraArgs = [
              "-F32"
              "-n"
              "boot"
            ];
          };
        };
        nixos = nixosPartition;
      }
      // lib.optionalAttrs (swapSize != "") {
        swap = swapPartition;
      };
    };
  };
}
