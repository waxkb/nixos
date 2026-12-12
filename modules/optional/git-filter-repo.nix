{
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.git-filter-repo ];
}
