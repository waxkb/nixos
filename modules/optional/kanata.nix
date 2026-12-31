{
  lib,
  ...
}:

{
  services.kanata = {
    enable = true;

    keyboards.default = {
      # An empty list lets kanata auto-detect keyboards. To limit it to one:
      # devices = [ "/dev/input/by-id/your-keyboard-event-kbd" ];
      devices = [ ];

      # The NixOS module generates defcfg itself, so don't add one below.
      config = ''
        (defsrc
          lctl lmet rctl lalt ralt
        )

        (defalias
          ;; A modifier behaves normally unless its opposite-hand twin is
          ;; physically held. Holding both Ctrls or both Alts switches to the
          ;; remapped layer, where the Windows key sends Left Ctrl + Left Alt.
          lctl-on  (switch
                     ((input real rctl)) (layer-switch remapped) break
                     () lctl break)
          rctl-on  (switch
                     ((input real lctl)) (layer-switch remapped) break
                     () rctl break)
          lalt-on  (switch
                     ((input real ralt)) (layer-switch remapped) break
                     () lalt break)
          ralt-on  (switch
                     ((input real lalt)) (layer-switch remapped) break
                     () ralt break)

          ;; Releasing either member of the held pair returns to the base
          ;; layer, unless the other pair is still held.
          lctl-off (switch
                     ((and (input real lalt) (input real ralt))) (layer-switch remapped) break
                     ((input real rctl)) (layer-switch base) break
                     () lctl break)
          rctl-off (switch
                     ((and (input real lalt) (input real ralt))) (layer-switch remapped) break
                     ((input real lctl)) (layer-switch base) break
                     () rctl break)
          lalt-off (switch
                     ((and (input real lctl) (input real rctl))) (layer-switch remapped) break
                     ((input real ralt)) (layer-switch base) break
                     () lalt break)
          ralt-off (switch
                     ((and (input real lctl) (input real rctl))) (layer-switch remapped) break
                     ((input real lalt)) (layer-switch base) break
                     () ralt break)

          ;; Windows key sends Left Ctrl + Left Alt
          ca (multi lctl lalt)
        )

        (deflayer base
          @lctl-on lmet @rctl-on @lalt-on @ralt-on
        )

        (deflayer remapped
          @lctl-off @ca @rctl-off @lalt-off @ralt-off
        )
      '';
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
