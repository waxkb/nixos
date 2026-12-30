# description: Noctalia Wayland desktop shell
{
  pkgs,
  inputs,
  ...
}:
{
  imports = [ ./desktop.nix ];

  nixpkgs.overlays = [ inputs.noctalia.overlays.default ];

  environment.systemPackages = [ pkgs.noctalia ];
}
