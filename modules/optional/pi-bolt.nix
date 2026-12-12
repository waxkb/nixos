# description: Pi-Bolt, the pi coding agent launcher
{
  pkgs,
  inputs,
  ...
}:
{
  environment.systemPackages = [
    inputs.pi-bolt-nix.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
