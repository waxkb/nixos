# Everything on top of the desktop profile for a full workstation.
{
  imports = [
    ./desktop.nix

    # keep-sorted start
    ../../modules/optional/activate-linux.nix
    ../../modules/optional/astyle.nix
    ../../modules/optional/distrobox.nix
    ../../modules/optional/file.nix
    ../../modules/optional/git-filter-repo.nix
    ../../modules/optional/glide.nix
    ../../modules/optional/hf.nix
    ../../modules/optional/hyperfine.nix
    ../../modules/optional/hyprlock.nix
    ../../modules/optional/hyprpicker.nix
    ../../modules/optional/latest-kernel.nix
    ../../modules/optional/libnotify.nix
    ../../modules/optional/location.nix
    ../../modules/optional/nix-graph.nix
    ../../modules/optional/nix-ld.nix
    ../../modules/optional/nix-tree.nix
    ../../modules/optional/nvidia-container-toolkit.nix
    ../../modules/optional/openrgb.nix
    ../../modules/optional/pixtuoid.nix
    ../../modules/optional/playerctl.nix
    ../../modules/optional/podman.nix
    ../../modules/optional/powershell.nix
    ../../modules/optional/rust.nix
    ../../modules/optional/stress-ng.nix
    ../../modules/optional/stylua.nix
    ../../modules/optional/surge-downloader.nix
    ../../modules/optional/tree.nix
    ../../modules/optional/xwayland-satellite.nix
    ../../modules/optional/yubikey.nix
    ../../modules/optional/zathura.nix
    # keep-sorted end
  ];
}
