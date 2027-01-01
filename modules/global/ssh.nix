# description: SSH authorized keys for max and root
{
  ...
}:
let
  keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAYtq7fswJmuEneds6EISxwY+cMpGNXyEw3eyBrGTyWH maxwellr2028@gmail.com" # odin
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJKpBp4TPrwPPqJJbjVc6p/XjyW9hz7OepcJY6DTwWJt maxwellr2028@gmail.com" # mac
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJWf08AE2yj3IZ7dJQarEUplZGtPeEXjr9nYlWDizbqs maxwellr2028@gmail.com" # hoenir
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP4cdDKR0zeK1jwkLXvv8w5CFOqoF0qo2egkvsSjj2fu maxwellr2028@gmail.com" # phone
  ];
in
{
  users.users.max.openssh.authorizedKeys.keys = keys;
  users.users.root.openssh.authorizedKeys.keys = keys;
}
