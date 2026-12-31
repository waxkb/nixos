# description: Steam and GameMode
{
  pkgs,
  ...
}:
{
  imports = [ ./desktop.nix ];

  programs.steam = {
    enable = true;
    extraCompatPackages = with pkgs; [
      proton-ge-bin
    ];
  };
  programs.gamemode.enable = true;
}
