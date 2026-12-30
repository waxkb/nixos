# description: Zsh shell (default for max and root)
{
  pkgs,
  ...
}:
{
  programs.zsh.enable = true;
  programs.zsh.enableCompletion = true;
  programs.zsh.enableGlobalCompInit = true;

  users.users.max.shell = pkgs.zsh;
  users.users.root.shell = pkgs.zsh;
}
