{ lib, pkgs, ... }:
let
  # Runs from the modprobe install hook before apple_gmux probes. Apple's
  # firmware boots with the gmux panel mux on the discrete GPU; i915 probes
  # after apple_gmux and would then drive the panel on the iGPU while the mux
  # is still on the (unbound) dGPU, leaving the screen black. Flip the mux to
  # the Intel iGPU first so apple_gmux snapshots IGD and also replays IGD on
  # S3 resume.
  #
  # Classic PIO gmux only (MacBookPro8,x/9,x): the PNP device APP000b owns the
  # I/O window at 0x700. Retinas and T2 Macs use indexed/MMIO gmux registers;
  # leave those alone.
  gmuxPreprobe = pkgs.writeShellScript "apple-gmux-preprobe" ''
    if ${pkgs.gnugrep}/bin/grep -qs 'APP000b' /sys/bus/pnp/devices/*/id \
      && ${pkgs.gnugrep}/bin/grep -qs 'io 0x700-0x7fe' /sys/bus/pnp/devices/*/resources \
      && ! ${pkgs.gnugrep}/bin/grep -qE '(^| )(nomodeset|gmux_noflip)( |$)' /proc/cmdline \
      && [ -e /dev/port ]
    then
      # GMUX_PORT_SWITCH_DISPLAY (0x10): 2 = IGD, 3 = DIS.
      printf '\002' | ${pkgs.coreutils}/bin/dd of=/dev/port bs=1 seek=$((0x710)) conv=notrunc 2>/dev/null || true
      # GMUX_PORT_SWITCH_DDC (0x28): 1 = IGD, 2 = DIS.
      printf '\001' | ${pkgs.coreutils}/bin/dd of=/dev/port bs=1 seek=$((0x728)) conv=notrunc 2>/dev/null || true
    fi
    exec ${pkgs.kmod}/bin/modprobe --ignore-install apple_gmux "$@"
  '';
in
{
  # Older Apple laptops (MacBookPro9,1 / 10,1, mid-2012 Ivy Bridge with Intel
  # HD 4000; the 15" models also carry a Kepler GT 650M dGPU behind an
  # Apple gmux). Picked by the installer when DMI reports Apple Inc.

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

    # Route the gmux panel mux to the Intel iGPU before apple_gmux probes.
    install apple_gmux ${gmuxPreprobe} $CMDLINE_OPTS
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

  # Dual-GPU MacBookPros leave the EFI simple-framebuffer (simpledrm)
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

  # Once the gmux is on the Intel iGPU, the leftover simpledrm card (on the
  # unbound dGPU) cannot show on the panel anymore but still owns fbcon. Wait
  # for i915, remove the simple-framebuffer device and rebind fbcon so the VT
  # console and tuigreet attach to i915drmfb. Ordered before greetd so the
  # login prompt never renders into the dead GPU.
  systemd.services.mac-gmux-console = {
    description = "Move the VT console from simpledrm to the Intel iGPU";
    wantedBy = [ "multi-user.target" ];
    before = [
      "display-manager.service"
      "greetd.service"
    ];
    after = [ "systemd-udevd.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      i=0
      while [ "$i" -lt 300 ] && [ ! -e /sys/bus/pci/drivers/i915/0000:00:02.0 ]; do
        sleep 0.1
        i=$((i + 1))
      done
      # Bail out if i915 never bound (no fallback framebuffer to move to).
      [ -e /sys/bus/pci/drivers/i915/0000:00:02.0 ] || exit 0
      ${pkgs.gnugrep}/bin/grep -q i915drmfb /proc/fb || exit 0

      if [ -e /sys/bus/platform/drivers/simple-framebuffer/simple-framebuffer.0 ]; then
        echo simple-framebuffer.0 > /sys/bus/platform/drivers/simple-framebuffer/unbind || true
      fi
      for v in /sys/class/vtconsole/vtcon*; do
        case "$(${pkgs.coreutils}/bin/cat "$v/name" 2>/dev/null)" in
          *"frame buffer device"*)
            echo 0 > "$v/bind" || true
            echo 1 > "$v/bind" || true
            ;;
        esac
      done
    '';
  };

  # FaceTime HD camera is deliberately left out: it needs the out-of-tree
  # facetimehd module plus facetimehd-firmware/calibration, and the module
  # does not track current kernels, so it would break builds.
}
