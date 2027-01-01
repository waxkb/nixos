# Live installer ISO. Build with `nix build .#iso` from the repo root.
{
  pkgs,
  inputs,
  bootstraps,
  self,
  ...
}:
{
  imports = [
    # Official minimal installation CD profile, using the current mainline
    # kernel and explicitly without ZFS. The bcachefs module in the default
    # 6.18 kernel does not compile against that kernel's inode API, while
    # the same module builds against linuxPackages_latest.
    "${inputs.nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal-new-kernel-no-zfs.nix"

    # Older MacBook Wi-Fi (BCM4331) needs b43 + its cut firmware and the
    # applesmc/hid_apple/bcm5974 modules. Sharing the installed system's
    # hardware module keeps the live image and installed hosts in sync.
    ../hardware/macbook.nix
  ];

  nixpkgs.config.allowUnfree = true;

  # The live kernel needs bcachefs so disko can mount the target filesystem.
  boot.supportedFilesystems = [ "bcachefs" ];

  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # Minimal bootstrap closures installed by installer/install.sh. Storing
  # their store paths as text pulls their whole closure into the ISO's
  # store, so installing a bootstrap needs no building and no network.
  environment.etc."nixos-installer/bootstrap-generic".text = "${bootstraps.generic}";
  environment.etc."nixos-installer/bootstrap-macbook".text = "${bootstraps.macbook}";

  # The installer reads the shared disko layout from the baked repo copy.
  environment.etc."nixos-installer/repo-path".text = "${self.outPath}";
  environment.etc."nixos-installer/install.sh".source = ../../installer/install.sh;

  # Everything install.sh shells out to, beyond what the minimal ISO already
  # carries.
  environment.systemPackages = with pkgs; [
    bcachefs-tools
    curl
    disko
    dmidecode
    dosfstools # mkfs.vfat
    efibootmgr
    git
    iw # wireless debugging (b43 on MacBooks)
    gptfdisk # sgdisk
    openssh # ssh-keygen (explicit: install.sh generates the user's key)
    openssl # openssl passwd -6
    parted # partprobe
    pciutils # lspci
    stow # dotfiles
    usbutils
    util-linux # lsblk, wipefs, mount, swapon, udevadm
    whois # mkpasswd
  ];

  # Keep NetworkManager enabled for easy Wi-Fi connectivity in the installer.
  networking.networkmanager.enable = true;
}
