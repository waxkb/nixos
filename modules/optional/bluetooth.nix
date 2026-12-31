# description: Bluetooth support (BlueZ + blueman)
{
  lib,
  ...
}:
{
  # Selecting this module means "turn bluetooth on" (mkDefault so
  # modules/hardware/laptop.nix can still mkForce it off on laptops).
  hardware.bluetooth = {
    enable = lib.mkDefault true;
    powerOnBoot = lib.mkDefault true;
    settings = {
      General = {
        Experimental = true;
      };
    };
  };
  services.blueman.enable = lib.mkDefault true;
}
