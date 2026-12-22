# description: Location services (geoclue2)
{
  lib,
  ...
}:
{
  # Selecting this module means "turn location on"; a module that only set
  # mkDefault false was a no-op when picked (odin had it imported for nothing).
  services.geoclue2.enable = lib.mkDefault true;
}
