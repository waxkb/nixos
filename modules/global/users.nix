{
  config,
  lib,
  pkgs,
  inputs,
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

    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGh6KWt6dNi46lrhhzfS54012/UPitFzhRWlDDNqb+To maxwellr2028@gmail.com"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKcsbASHuRQ8fO94Fh5xRYsesaSRfAYFAkTBQc/0pqOR waxkb-nixos"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGfR2AE7sKe2likxOUlaR5JR3o5wvSF71ryIbvG3p2OC maxwellr2028@gmail.com" # mac
    ];
  };

  users.users.root = {
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGh6KWt6dNi46lrhhzfS54012/UPitFzhRWlDDNqb+To maxwellr2028@gmail.com"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKcsbASHuRQ8fO94Fh5xRYsesaSRfAYFAkTBQc/0pqOR waxkb-nixos"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGfR2AE7sKe2likxOUlaR5JR3o5wvSF71ryIbvG3p2OC maxwellr2028@gmail.com" # mac
    ];
  };
}
