{ pkgs, zen-browser, inputs, ... }:

{
  environment.systemPackages = with pkgs; [
    activate-linux
    bibata-cursors
    btop
    claude-code
    cliphist
    cmake
    codex
    curl
    discord-canary
    efibootmgr
    fastfetch
    fd
    ffmpeg
    fzf
    gcc
    gdu
    gh
    git
    gita
    gptfdisk
    hyprlock
    hyprpicker
    imagemagick
    infisical
    iwd
    jdk
    jq
    kitty
    libnotify
    libxkbcommon
    llama-cpp
    lm_sensors
    mprime
    mpv
    neovim
    niri
    noctalia-shell
    obs-studio
    ollama
    openclaw
    opencode
    parallel-full
    parted
    pavucontrol
    pkg-config
    playerctl
    pulseaudio
    python314
    libsForQt5.qtgraphicaleffects
    libsForQt5.qtmultimedia
    libsForQt5.qtquickcontrols
    libsForQt5.qtquickcontrols2
    libsForQt5.qtsvg
    pkgs.kdePackages.qtvirtualkeyboard
    msr-tools
    rofi
    smartmontools
    starship
    stress-ng
    stow
    swww
    texliveFull
    tofi
    unzip
    ventoy-full
    vesktop
    vicinae
    vscode
    wev
    wget
    wl-clipboard
    xwayland-satellite
    yazi
    zathura
    zathuraPkgs.zathura_pdf_poppler
    zen-browser.packages.${system}.default
    zenmonitor
    zsh
    (let
      matugenFixed = pkgs.writeShellScriptBin "matugen" ''
        #!/usr/bin/env bash

        args=()
        for arg in "$@"; do
          case "$arg" in
            file://*)
              args+=("$(printf '%s\n' "$arg" | sed 's|^file://||')")
              ;;
            *)
              args+=("$arg")
              ;;
          esac
        done

        exec ${pkgs.matugen}/bin/matugen --base16-backend wal --source-color-index 0 "''${args[@]}"
      '';
    in matugenFixed)
  ];
}
