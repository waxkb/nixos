# description: Niri scrollable-tiling Wayland compositor
{
  ...
}:
{
  imports = [ ./desktop.nix ];

  programs.niri.enable = true;
  programs.niri.useNautilus = false;
}
