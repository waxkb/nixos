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
  boot.kernelModules = [
    "i2c-dev"
    "i2c-piix4"
    "i2c-i801"
  ];
  users.users.max.extraGroups = [ "i2c" ];
  # systemd.services.openrgb-off = {
  #   description = "Turn off RGB via OpenRGB at boot";
  #   after = [ "openrgb.service" ];
  #   wantedBy = [ "multi-user.target" ];
  #   serviceConfig = {
  #     Type = "oneshot";
  #     ExecStart = "${pkgs.openrgb}/bin/openrgb --mode off";
  #   };
  # };
}
