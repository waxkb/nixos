{ ... }:
{
  imports = [
    (import ../../lib/disko-layout.nix {
      device = "/dev/mmcblk0";
      swapSize = "16G";
    })
  ];
}
