# description: activate-linux overlay
{
  pkgs,
  ...
}:
{
  environment.systemPackages = [ pkgs.huggingface-cli ];
}
