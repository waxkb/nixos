# description: SignalRGB (proprietary Debian package, run via buildFHSEnv)
{
  lib,
  pkgs,
  ...
}:
let
  version = "2.5.85-7583";

  # The upstream .deb: Qt6 + Ultralight + QtWebEngine, everything bundled in
  # /opt/signalrgb. We only extract it; the FHS env provides the system libs.
  signalrgb-unwrapped = pkgs.stdenvNoCC.mkDerivation {
    pname = "signalrgb-unwrapped";
    inherit version;

    src = pkgs.fetchurl {
      url = "https://pkgs.signalrgb.com/apt/pool/beta/main/s/signalrgb/signalrgb_${version}_amd64.deb";
      hash = "sha256-pKi8h9ogwgige8+/MFyZE2i2HAg+zs0nU/MCi8Ei8cg=";
    };

    nativeBuildInputs = with pkgs; [
      binutils
      dpkg
      zstd
    ];

    unpackPhase = ''
      runHook preUnpack
      mkdir extract
      cd extract
      ar x "$src"
      tar --zstd -xf data.tar.zst
      runHook postUnpack
    '';

    dontConfigure = true;
    dontBuild = true;
    dontPatchELF = true;
    dontAutoPatchelf = true;

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r opt $out/opt
      cp -r usr $out/usr
      runHook postInstall
    '';
  };

  # System libraries the bundled /opt/signalrgb payload expects to find in
  # the standard FHS paths. Closures are included so transitive deps
  # (e.g. curl -> nghttp2/psl) are present too.
  signalrgb-libs = with pkgs; [
    alsa-lib
    at-spi2-atk
    brotli
    bzip2
    cairo
    curl
    dbus
    expat
    fontconfig
    freetype
    gdk-pixbuf
    glib
    gtk3
    harfbuzz
    libdrm
    libglvnd
    libkrb5
    libpulseaudio
    libsecret
    libx11
    libxcomposite
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxkbfile
    libxrandr
    libxrender
    libxshmfence
    libxtst
    libXScrnSaver
    mesa
    nspr
    nss
    openssl
    pango
    pipewire
    stdenv.cc.cc.lib
    systemd
    tesseract
    wayland
    xcbutil
    xcbutilcursor
    xcbutilimage
    xcbutilkeysyms
    xcbutilrenderutil
    xcbutilwm
    xkeyboard-config
    zlib
    zstd
  ];

  # The vendor's udev rule file (extracted verbatim from the binary). The
  # 72- prefix is load-bearing: systemd applies the uaccess ACL from
  # 73-seat-late.rules, so a later-sorting file would silently do nothing.
  signalrgb-rules = pkgs.runCommand "signalrgb-udev-rules" { } ''
    mkdir -p $out/etc/udev/rules.d
    cp ${./signalrgb.rules} $out/etc/udev/rules.d/72-signalrgb.rules
    # /bin/chmod does not exist on NixOS; point the RAPL rule at coreutils.
    substituteInPlace $out/etc/udev/rules.d/72-signalrgb.rules \
      --replace-quiet '/bin/chmod' '${pkgs.coreutils}/bin/chmod'
  '';

  # udev's TAG-= did not actually drop the tag (udevadm still listed
  # power-switch after the removal), so override systemd's
  # 70-power-switch.rules and skip the EVision keyboard up front.
  signalrgb-power-switch-rules = pkgs.writeTextDir "etc/udev/rules.d/70-power-switch.rules" ''
    ACTION=="remove", GOTO="power_switch_end"

    # EVision/Telink wireless keyboard (320f:5088) can emit spurious key events;
    # do not let logind treat it as a system power button.
    SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_VENDOR_ID}=="320f", ENV{ID_MODEL_ID}=="5088", GOTO="power_switch_end"

    SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT_SWITCH}=="1", TAG+="power-switch"
    SUBSYSTEM=="input", KERNEL=="event*", ENV{ID_INPUT_KEY}=="1", TAG+="power-switch"

    LABEL="power_switch_end"
  '';

  signalrgb = pkgs.buildFHSEnv {
    name = "signalrgb";
    targetPkgs = _: signalrgb-libs;
    includeClosures = true;
    runScript = "/usr/bin/signalrgb-logged";

    # Hide the EVision/Telink wireless keyboard (320f:5088) from SignalRGB.
    # Its EVision plugin writes 64-byte HID reports to the keyboard, which
    # makes the firmware flood the interrupt endpoint (kernel: "usb 3-2:
    # input irq status -75 received") and emit spurious key events - including
    # KEY_POWER, which makes logind power the machine off. Binding /dev/null
    # over the keyboard's hidraw nodes keeps them openable (so SignalRGB's
    # own permission check still passes) while making hidapi's ioctls fail,
    # so the plugin never writes to the device. Node numbers are resolved at
    # launch because they are not stable across boots.
    extraPreBwrapCmds = ''
      signalrgb_mask_args=()
      for h in /sys/class/hidraw/hidraw*; do
        [ -e "$h" ] || continue
        if grep -qiE 'HID_ID=.*320F.*5088' "$h/device/uevent" 2>/dev/null; then
          signalrgb_mask_args+=(--bind /dev/null "/dev/''${h##*/}")
        fi
      done
    '';
    extraBwrapArgs = [ ''"''${signalrgb_mask_args[@]}"'' ];

    extraBuildCommands = ''
            mkdir -p $out/opt
            cp -a ${signalrgb-unwrapped}/opt/signalrgb $out/opt/signalrgb
            chmod -R u+w $out/opt

            mkdir -p $out/usr/bin
            cp ${signalrgb-unwrapped}/usr/bin/signalrgb $out/usr/bin/signalrgb
            chmod u+w $out/usr/bin/signalrgb

            # Wrap the launcher so stdout/stderr are always captured; the app can
            # take the machine down, so we want a log for the next run.
            cat > $out/usr/bin/signalrgb-logged <<'EOF'
      #!/bin/sh
      statedir="''${XDG_STATE_HOME:-$HOME/.local/state}"
      mkdir -p "$statedir/signalrgb"
      log="$statedir/signalrgb/signalrgb.log"
      printf '\n=== %s signalrgb start (args: %s) ===\n' "$(date -Is)" "$*" >> "$log"
      exec > >(tee -a "$log") 2>&1
      exec /usr/bin/signalrgb "$@"
      EOF
            chmod +x $out/usr/bin/signalrgb-logged

            # SignalRGB asks for libbz2.so.1.0 (the Debian SONAME), but nixpkgs'
            # libbz2 has SONAME libbz2.so.1, so ldconfig never registers the 1.0
            # name. The launcher already puts /opt/signalrgb/lib on
            # LD_LIBRARY_PATH, so drop a compat symlink there.
            ln -sf ${lib.getLib pkgs.bzip2}/lib/libbz2.so.1.0 $out/opt/signalrgb/lib/libbz2.so.1.0

            # The app's own permission check (AreUdevRulesInstalled) reads
            # /etc/udev/rules.d/72-signalrgb.rules. Inside the sandbox /etc/udev is
            # bound from this rootfs (not the host's /etc/udev), so the rule file has
            # to exist here too or the check fails and the Setup Required dialog is
            # shown even when the host is correctly configured.
            chmod -R u+w $out/etc/udev 2>/dev/null || true
            mkdir -p $out/etc/udev/rules.d
            cp ${signalrgb-rules}/etc/udev/rules.d/72-signalrgb.rules $out/etc/udev/rules.d/72-signalrgb.rules
    '';
  };

  # Gives the portal a matching app id and puts SignalRGB in the app launcher.
  signalrgb-desktop = pkgs.makeDesktopItem {
    name = "signalrgb";
    desktopName = "SignalRGB";
    comment = "Control and sync your RGB with one free app";
    exec = "signalrgb %U";
    terminal = false;
    categories = [
      "Utility"
      "Settings"
    ];
  };
in
{
  environment.systemPackages = [
    signalrgb
    signalrgb-desktop
  ];

  # SignalRGB's own permission check expects the plugdev/i2c groups to exist.
  # The power-switch override is listed after systemd's package so its
  # 70-power-switch.rules wins in the udev-rules merger.
  services.udev.packages = lib.mkAfter [
    signalrgb-rules
    signalrgb-power-switch-rules
  ];

  # Groups the vendor rules assign devices to (plugdev is not created by NixOS).
  users.groups.plugdev = { };
  users.users.max.extraGroups = [
    "plugdev"
    "i2c"
    "dialout"
  ];
  hardware.i2c.enable = true;
  boot.kernelModules = [ "i2c-dev" ];

}
