# description: rtk
{
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.rtk ];
}
