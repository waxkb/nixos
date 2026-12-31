# description: KDE Connect phone-desktop integration
{
  lib,
  ...
}:
{
  # Selecting this module means "turn KDE Connect on".
  programs.kdeconnect.enable = lib.mkDefault true;
}
