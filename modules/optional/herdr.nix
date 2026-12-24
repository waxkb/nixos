{
  pkgs,
  inputs,
  ...
}:
{
  environment.systemPackages = [
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default
    pkgs.herdr-desktop
  ];
}
