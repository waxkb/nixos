{
  config,
  lib,
  ...
}:

let
  # Regular PC keyboards. Ctrl behaves normally unless the other Ctrl is
  # physically held; holding both Ctrls switches to the remapped layer, where
  # the Windows key sends Left Ctrl + Left Alt.
  pcConfig = ''
    (defsrc
      lctl lmet rctl
    )

    (defalias
      l-on  (switch
              ((input real rctl)) (layer-switch remapped) break
              () lctl break)
      r-on  (switch
              ((input real lctl)) (layer-switch remapped) break
              () rctl break)

      l-off (switch
              ((input real rctl)) (layer-switch base) break
              () lctl break)
      r-off (switch
              ((input real lctl)) (layer-switch base) break
              () rctl break)

      ;; Windows key sends Left Ctrl + Left Alt
      ca (multi lctl lalt)
    )

    (deflayer base
      @l-on lmet @r-on
    )

    (deflayer remapped
      @l-off @ca @r-off
    )
  '';

  # 2012 MacBook keyboard. The physical bottom row is
  #   fn control option command [space] command option
  # and the Linux keycodes for those keys are
  #   fn lctl lalt lmet rmet ralt.
  # Remap it to a Windows-style bottom row:
  #   control command alt alt [space] fn control
  # Holding both control keys (physical fn + right option) switches to the
  # remapped layer, where the super key (physical left control) sends Left
  # Ctrl + Left Alt.
  macConfig = ''
    (defsrc
      fn lctl lalt lmet rmet ralt
    )

    (defalias
      ;; Physical fn is the left control key.
      fn-on    (switch
                 ((input real ralt)) (layer-switch remapped) break
                 () lctl break)
      ;; Physical right option is the right control key.
      ralt-on  (switch
                 ((input real fn)) (layer-switch remapped) break
                 () rctl break)

      ;; Releasing either control returns to the base layer.
      fn-off   (switch
                 ((input real ralt)) (layer-switch base) break
                 () lctl break)
      ralt-off (switch
                 ((input real fn)) (layer-switch base) break
                 () rctl break)

      ;; Super key sends Left Ctrl + Left Alt while both controls are held.
      ca (multi lctl lalt)
    )

    (deflayer base
      @fn-on lmet lalt ralt fn @ralt-on
    )

    (deflayer remapped
      @fn-off @ca lalt ralt fn @ralt-off
    )
  '';
in
{
  services.kanata = {
    enable = true;

    keyboards.default = {
      # An empty list lets kanata auto-detect keyboards. To limit it to one:
      # devices = [ "/dev/input/by-id/your-keyboard-event-kbd" ];
      devices = [ ];

      # The NixOS module generates defcfg itself, so don't add one below.
      config = if config.networking.hostName == "mac" then macConfig else pcConfig;
    };
  };

  # The NixOS kanata module hardens the unit with PrivateNetwork=yes,
  # RestrictAddressFamilies=AF_UNIX and IPAddressDeny=any, which makes the
  # TCP server (--port) fail with EAFNOSUPPORT. Allow loopback-only TCP.
  systemd.services."kanata-default".serviceConfig = {
    PrivateNetwork = lib.mkForce false;
    RestrictAddressFamilies = lib.mkForce [
      "AF_UNIX"
      "AF_INET"
      "AF_INET6"
    ];
    IPAddressAllow = "localhost";
  };
}
