# description: SSH authorized keys for max and root
{
  ...
}:
let
  keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAYtq7fswJmuEneds6EISxwY+cMpGNXyEw3eyBrGTyWH maxwellr2028@gmail.com" # new odin
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGh6KWt6dNi46lrhhzfS54012/UPitFzhRWlDDNqb+To maxwellr2028@gmail.com"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKcsbASHuRQ8fO94Fh5xRYsesaSRfAYFAkTBQc/0pqOR waxkb-nixos"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGfR2AE7sKe2likxOUlaR5JR3o5wvSF71ryIbvG3p2OC maxwellr2028@gmail.com" # mac
  ];
in
{
  users.users.max.openssh.authorizedKeys.keys = keys;
  users.users.root.openssh.authorizedKeys.keys = keys;
}
