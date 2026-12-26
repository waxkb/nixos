# description: fzf fuzzy finder
{
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    fzf
    zsh-fzf-tab
    # previewer for FZF_CTRL_T_OPTS below
    bat
  ];

  programs.zsh.interactiveShellInit = ''
    # Enable fzf keybindings and completion
    export FZF_DEFAULT_OPTS="--no-scrollbar"
    export FZF_CTRL_T_OPTS="$FZF_DEFAULT_OPTS --preview 'bat --color=always --style=numbers --line-range=:500 {}' --preview-border none --height 40%"
    export FZF_CTRL_R_OPTS=""
    eval "$(fzf --zsh)"

    # Load fzf-tab after compinit
    source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
  '';
}
