{ ... }:
{
  imports = [
    ../../modules/hardware/cpu-intel.nix
    ../../modules/hardware/gpu-amd.nix
    ../../modules/hardware/gpu-intel.nix
    ../../modules/hardware/laptop.nix
    ../../modules/hardware/macbook.nix
  ];
}
