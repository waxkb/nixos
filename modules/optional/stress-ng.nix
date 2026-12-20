# description: activate-linux overlay
{
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.stress-ng ];
}
