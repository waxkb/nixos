# description: Podman containers with Docker compatibility
{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  services.hardware.openrgb = {
    enable = true;
    package = pkgs.openrgb-with-all-plugins;
  };
  environment.systemPackages = with pkgs; [ openrgb-with-all-plugins ];
}
