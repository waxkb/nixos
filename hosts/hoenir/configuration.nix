{
  ...
}:

{
  system.stateVersion = "26.11";

  time.timeZone = "America/Los_Angeles";

  # Chromebook-only Umbriel and Niri configs. The shared config.toml and
  # config.kdl include these files optionally, so no other host needs (or
  # sees) them; both apps watch the optional includes and reload when the
  # links appear. tmpfiles creates them idempotently on every boot instead
  # of a bespoke activation script.
  systemd.tmpfiles.rules = [
    "d /home/max/.config 0755 max users - -"
    "L+ /home/max/.config/umbriel-chromebook - - - - /home/max/dotfiles/umbriel-chromebook"
    "L+ /home/max/.config/niri-chromebook - - - - /home/max/dotfiles/niri-chromebook"
  ];
}
