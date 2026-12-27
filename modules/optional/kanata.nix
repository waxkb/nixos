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
          lctl lmet rctl
        )

        (defalias
          ;; Ctrl behaves normally unless the other Ctrl is physically held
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
