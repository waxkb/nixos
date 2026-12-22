{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  nixpkgs.config.allowUnfree = true;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    # max may pass --option / add substituters without sudo (root is the
    # nixpkgs default and is already included).
    trusted-users = [ "@wheel" ];
  };

  # Both hosts' hardware-configuration.nix derive AMD microcode updates from
  # this flag; leaving it off silently disables microcode and wifi/GPU firmware.
  hardware.enableRedistributableFirmware = true;

  # /tmp never fills a small root across reboots.
  boot.tmp.cleanOnBoot = true;

  # Weekly TRIM for NVMe/bcachefs.
  services.fstrim.enable = true;

  # Firmware updates (LVFS) for laptop and desktop components.
  services.fwupd.enable = true;

  documentation.enable = false;
  documentation.man.enable = false;

  services.desktopManager.gnome.enable = false;
}
