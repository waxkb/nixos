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
    # Plain launcher, no plugins compiled in: extensions are installed
    # imperatively (`pi-bolt install`) under ~/.pi/agent.
    pkgs.pi-bolt
  ];
}
