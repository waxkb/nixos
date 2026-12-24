{
  pkgs,
  inputs,
  ...
}:
{
  environment.systemPackages = [ inputs.iris.packages.${pkgs.system}.default ];
}
