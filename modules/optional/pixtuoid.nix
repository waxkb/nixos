# description: pixtuoid pixel office for AI coding agents
{
  pkgs,
  inputs,
  ...
}:
{
  environment.systemPackages = [
    # installs both `pixtuoid` and the `pixtuoid-hook` shim that `pixtuoid
    # connect` bakes into agent CLI configs; the input's fixup sets the
    # RUNPATH for the dlopened Wayland/Vulkan/ALSA libraries.
    inputs.pixtuoid.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
