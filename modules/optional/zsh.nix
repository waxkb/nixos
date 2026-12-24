# description: Zsh shell (default for max and root)
{
  pkgs,
  ...
}:
{
  programs.zsh.enable = true;

  # Keep /etc/zshrc from calling compinit; completion is initialized locally
  # (~/.zshrc) so third-party completion plugins can own the completion system.
  programs.zsh.enableGlobalCompInit = false;

  users.users.max.shell = pkgs.zsh;
  users.users.root.shell = pkgs.zsh;
}
