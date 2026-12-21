{
  ...
}:
{
  hardware.i2c.enable = true;
  boot.kernelModules = [ "i2c-dev" ];
  services.udev.extraRules = ''
    SUBSYSTEM=="hidraw", MODE="0666"
    SUBSYSTEM=="usb", MODE="0666"
  '';
}
