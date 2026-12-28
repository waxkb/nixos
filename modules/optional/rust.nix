{
  inputs,
  nixpkgs,
  pkgs,
  ...
}:
{
  nixpkgs.overlays = [ inputs.rust-overlay.overlays.default ];
  environment.systemPackages = [ pkgs.rust-bin.beta.latest.default ];
}
