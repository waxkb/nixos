# description: iwd wireless daemon
{
  lib,
  pkgs,
  ...
}:
{
  # Selecting this module means "use iwd for wifi". NetworkManager's wifi
  # backend and the daemon have to agree, and NetworkManager only disables
  # its built-in wpa_supplicant setup when the backend is set to "iwd".
  networking.networkmanager.wifi.backend = lib.mkDefault "iwd";
  networking.wireless.iwd = {
    enable = true;
    settings = {
      IPv6 = {
        Enabled = true;
      };
      Settings = {
        AutoConnect = true;
      };
    };
  };

  environment.systemPackages = [ pkgs.iwd ];
}
