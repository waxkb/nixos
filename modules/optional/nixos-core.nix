# description: manic-systems nixos-core module
{
  inputs,
  ...
}:
{
  imports = [ inputs.nixos-core.nixosModules.default ];

  system.nixos-core.enable = true;
}
