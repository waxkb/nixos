# description: Pi-Bolt, the pi coding agent launcher
{
  pkgs,
  inputs,
  ...
}:
let
  # The payload and the plugin scope come from the Pi-Bolt overlay. Extend a
  # copy so the rest of the system keeps the plain nixpkgs; `inputs.nixpkgs`
  # follows ours, so the result is the same derivation the flake input builds.
  piPkgs = pkgs.extend inputs.pi-bolt-nix.overlays.default;

  # Compiled in, so they are built-ins Pi-Bolt loads before any runtime copy.
  plugins = import ../../pkgs/pi-bolt-plugins { pkgs = piPkgs; };
in
{
  environment.systemPackages = [
    (piPkgs.pi-bolt.withPlugins (_: builtins.attrValues plugins))
  ];
}
