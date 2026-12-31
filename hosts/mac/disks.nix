{ ... }:
{
  imports = [
    (import ../../lib/disko-layout.nix {
      device = "/dev/sda";
      swapSize = "4G";
    })
  ];
}
