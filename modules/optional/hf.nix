# description: activate-linux overlay
{
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.hugging-face-cli ];
}
