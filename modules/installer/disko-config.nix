# disko config used by installer/install.sh on the live ISO:
#   disko --mode destroy,format,mount --argstr device /dev/sda --argstr swapSize 16G ...
{
  lib,
  device ? "/dev/sda",
  swapSize ? "",
  ...
}:
{
  disko.devices = import ../../lib/disko-devices.nix { inherit lib device swapSize; };
}
