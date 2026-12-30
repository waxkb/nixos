{ ... }:
{
  imports = [
    (import ../../lib/disko-layout.nix {
      device = "/dev/nvme0n1";
    })
  ];
}
