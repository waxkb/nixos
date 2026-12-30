# description: Steam and GameMode
{
  config,
  lib,
  pkgs,
  inputs,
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
