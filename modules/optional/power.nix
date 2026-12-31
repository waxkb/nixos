# description: Power profiles daemon + upower
{
  lib,
  ...
}:
{
  # Selecting this module means "turn the power stack on"; mkDefault so
  # laptop.nix (or a host) can still override.
  services.power-profiles-daemon.enable = lib.mkDefault true;
  services.upower.enable = lib.mkDefault true;
}
