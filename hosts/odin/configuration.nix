{
  lib,
  ...
}:

{
  system.stateVersion = "25.11";

  # This box is NVIDIA-only: keep the iGPU off. Generic new hosts do
  # NOT set this; hybrid laptops need both GPUs.
  boot.kernelParams = [ "amdgpu.enable=0" ];

  boot.initrd.includeDefaultModules = false;
}
