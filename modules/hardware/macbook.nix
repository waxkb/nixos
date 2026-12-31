{ lib, pkgs, ... }:
{
  # Older Apple laptops (MacBookPro9,1 / MacBookPro10,1, mid-2012 Ivy Bridge
  # with Intel HD 4000). Picked by the installer when DMI reports Apple Inc.

  # Wi-Fi: the Broadcom BCM4331 (14e4:4331) card is matched by two in-kernel
  # drivers, b43 and brcmsmac. b43 is the one that actually works on the
  # 4331, and it needs the cut proprietary ucode29 firmware, which lives
  # outside enableRedistributableFirmware (unfree; opts.nix already sets
  # nixpkgs.config.allowUnfree). The closed broadcom-wl package is not an
  # option: it does not build against current kernels and carries known CVEs.
  hardware.firmware = [ pkgs.b43Firmware_6_30_163_46 ];

  boot.kernelModules = [
    "applesmc" # SMC sensors / fans
    "b43" # BCM4331 Wi-Fi
    "bcm5974" # trackpad
    "hid_apple" # Mac keyboard (fn, eject, brightness)
  ];

  # brcmsmac claims the same PCI id as b43 and loses the race sometimes; the
  # dual-GPU models' Kepler GT 650M is unsupported by the open NVIDIA module
  # and the panel is wired to Intel anyway, so keep the dGPU unbound.
  boot.blacklistedKernelModules = [
    "brcmsmac"
    "nouveau"
    "nvidia"
  ];

  boot.extraModprobeConfig = ''
    # fn keys act as media keys by default (fnmode=1 gives plain F1-F12).
    options hid_apple fnmode=2
  '';

  # Ivy Bridge S3 suspend is reliable on these; pin it so a future kernel
  # defaulting to s2idle does not hit the Mac's buggy firmware.
  boot.kernelParams = [ "mem_sleep_default=deep" ];

  # Mac EFI rejects / ignores efibootmgr writes. Let systemd-boot install its
  # removable fallback at /EFI/BOOT/BOOTX64.EFI instead; the firmware's
  # Option-key menu then lists it as "EFI Boot" and boots it without a
  # boot entry. This also keeps nixos-install from failing in the live ISO.
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  # SMC-driven fan control.
  services.mbpfan.enable = true;

  # Dual-GPU MacBookPros (10,1) leave the EFI simple-framebuffer (simpledrm)
  # registered on the unbound NVIDIA dGPU, and Apple firmware marks that dGPU
  # as boot_vga=1 while the panel is wired to the Intel iGPU (boot_vga=0).
  # wlroots' DRM autodiscovery puts the boot_vga card first, so it selects the
  # simpledrm card as primary, EGL finds no hardware driver there, and the
  # compositor dies with "Software rendering detected" / "Failed to initialize
  # EGL context". wlroots splits WLR_DRM_DEVICES on ':', so the udev by-path link
  # (pci-0000:00:02.0-card) is unusable there; create a colon-free stable alias
  # for the Intel iGPU card and point wlroots (umbriel, sway) at it instead.
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="card*", ENV{ID_PATH}=="pci-0000:00:02.0", SYMLINK+="dri/igpu"
  '';
  environment.sessionVariables.WLR_DRM_DEVICES = "/dev/dri/igpu";

  # FaceTime HD camera is deliberately left out: it needs the out-of-tree
  # facetimehd module plus facetimehd-firmware/calibration, and the module
  # does not track current kernels, so it would break builds.
}
