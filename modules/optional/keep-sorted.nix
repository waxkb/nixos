# description: keep-sorted line/block sorter
{
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.keep-sorted ];
}
