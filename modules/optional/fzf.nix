# description: fzf fuzzy finder
{
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    fzf
    zsh-fzf-tab
  ];

  programs.zsh.interactiveShellInit = ''
    # Enable fzf keybindings and completion
    eval "$(fzf --zsh)"

    # Load fzf-tab after compinit
    source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
  '';
}
