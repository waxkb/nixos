# description: Pi-Bolt, the pi coding agent launcher
{
  pkgs,
  inputs,
  ...
}:
{
  # Gives this system's nixpkgs `pi-bolt` and `piBoltPlugins`.
  nixpkgs.overlays = [ inputs.pi-bolt-nix.overlays.default ];

  environment.systemPackages = [
    # Compiled in (AOT), so these load as built-ins rather than interpreted
    # extensions: `pi-bolt doctor` lists them and no ~/.pi copy is needed.
    # Recipes live in pkgs/pi-bolt-plugins; that is also where update.sh is.
    (pkgs.pi-bolt.withPlugins (
      _: builtins.attrValues (import ../../pkgs/pi-bolt-plugins { inherit pkgs; })
    ))
  ];
}
