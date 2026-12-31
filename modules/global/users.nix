{
  lib,
  ...
}:
{
  # Passwords are set at install time (installer/install.sh) and kept across
  # switches; host configs no longer carry hashedPassword values.
  users.mutableUsers = lib.mkDefault true;

  users.users.max = {
    isNormalUser = true;
    description = "max";

    extraGroups = [
      "wheel"
      "networkmanager"
    ];
  };
}
