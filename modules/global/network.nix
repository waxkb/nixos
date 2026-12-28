{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
{
  networking.networkmanager.enable = true;

  # No boot delay waiting for a link that niri/greetd never needs.
  systemd.services.NetworkManager-wait-online.enable = false;

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
      AllowUsers = [
        "max"
        "root"
      ];
      MaxAuthTries = 5;
      # Trusted Tailscale mesh is exempt from penalties; anything else gets
      # short, sane bans instead of an hour-long ban from one hiccup.
      PerSourcePenaltyExemptList = "100.64.0.0/10";
      PerSourcePenalties = "crash:60s authfail:60s max:600s";
    };
  };

  # networking.nameservers alone does NOT decide where queries go: on NixOS
  # networking.resolvconf defaults to true, and openresolv ignores
  # nameservers, so NetworkManager's DHCP servers (Comcast) and Tailscale's
  # MagicDNS each registered their own record. /etc/resolv.conf ended up
  # holding only Tailscale's 100.100.100.100.
  #
  # systemd-resolved owns /etc/resolv.conf instead. Enabling it also makes
  # NixOS disable resolvconf and point NetworkManager at resolved, while
  # Tailscale switches to programming resolved over D-Bus -- so MagicDNS
  # (ssh max@odin) keeps working.
  networking.nameservers = [
    "1.1.1.1"
    "1.0.0.1"
    "2606:4700:4700::1111"
    "2606:4700:4700::1001"
  ];

  services.resolved = {
    enable = true;
    settings.Resolve = {
      # DNS defaults to networking.nameservers above. The route-only "~."
      # makes the global servers match every name, which outranks a link
      # that is merely on the default route (returns MAYBE in resolved's
      # routing). FallbackDNS only kicks in when no server is known at all.
      Domains = [ "~." ];
      FallbackDNS = [
        "9.9.9.9"
        "149.112.112.112"
      ];
    };
  };

  # "~." alone still leaves Comcast in the picture: NetworkManager pushes
  # the DHCP servers and search domain (hsd1.wa.comcast.net) to resolved as
  # a per-link scope. In resolved every search domain also routes, so that
  # scope matches better than the global "~." for names under
  # hsd1.wa.comcast.net and for single-label names (ssh odin), where
  # wlan0 returns YES+1 against the global YES+0. Tailscale makes it worse:
  # it reads resolved's link servers back as quad-100's upstream pool, so
  # Comcast answers general queries too.
  #
  # So cut NetworkManager out of DNS:
  #   * main.dns = "none" overrides the "systemd-resolved" NixOS sets when
  #     resolved is enabled, and NM then also leaves /etc/resolv.conf to
  #     resolved (rc-manager unmanaged).
  #   * main.systemd-resolved = false is required on top of that, because
  #     NM keeps its resolved plugin active regardless of main.dns.
  networking.networkmanager.settings.main = {
    dns = "none";
    systemd-resolved = false;
  };

  # If you ever join a network whose own DNS you need (captive login portal,
  # work LAN with internal hostnames, VPN), use the per-connection variant
  # below instead:
  #   1. Comment out the `settings.main` block right above so NetworkManager
  #      feeds resolved again (NixOS then sets networking.networkmanager.dns
  #      back to "systemd-resolved" on its own).
  #   2. Uncomment ensureProfiles and put the wifi passphrases in a root-only
  #      env file (keeps them out of the Nix store), e.g.
  #      /run/secrets/nm.env with `NM_PSK_CJM=...` and `NM_PSK_WAXKB=...`.
  #      `ignore-auto-dns` + empty `dns-search` stop NM from registering the
  #      DHCP servers / search domains on those profiles. For a network whose
  #      own DNS you DO want, just leave those three lines out of its profile.
  #   3. Delete the old imperative profiles once so NetworkManager does not
  #      show duplicates:  nmcli con delete cjm Waxkb "Wired connection 1"
  #
  #   networking.networkmanager.ensureProfiles = {
  #     environmentFiles = [ "/run/secrets/nm.env" ];
  #     profiles = {
  #       cjm = {
  #         connection = {
  #           id = "cjm";
  #           type = "wifi";
  #           permissions = "";
  #         };
  #         wifi = {
  #           mode = "infrastructure";
  #           ssid = "cjm";
  #         };
  #         wifi-security = {
  #           key-mgmt = "wpa-psk";
  #           psk = "$NM_PSK_CJM";
  #         };
  #         ipv4 = {
  #           method = "auto";
  #           ignore-auto-dns = true;
  #           dns-search = "";
  #         };
  #         ipv6 = {
  #           method = "auto";
  #           ignore-auto-dns = true;
  #           dns-search = "";
  #         };
  #       };
  #       Waxkb = {
  #         connection = { id = "Waxkb"; type = "wifi"; permissions = ""; };
  #         wifi = { mode = "infrastructure"; ssid = "Waxkb"; };
  #         wifi-security = { key-mgmt = "wpa-psk"; psk = "$NM_PSK_WAXKB"; };
  #         ipv4 = { method = "auto"; ignore-auto-dns = true; dns-search = ""; };
  #         ipv6 = { method = "auto"; ignore-auto-dns = true; dns-search = ""; };
  #       };
  #       wired = {
  #         connection = { id = "Wired connection 1"; type = "ethernet"; permissions = ""; };
  #         ipv4 = { method = "auto"; ignore-auto-dns = true; dns-search = ""; };
  #         ipv6 = { method = "auto"; ignore-auto-dns = true; dns-search = ""; };
  #       };
  #     };
  #   };
  #
  # Quick no-rebuild workaround while travelling: NetworkManager no longer
  # touches resolved at all, so you can just point the interface at the
  # network's resolver by hand (lasts until the link reconnects):
  #   resolvectl dns wlan0 10.0.0.1
  #   resolvectl domain wlan0 '~corp.example.com'
}
