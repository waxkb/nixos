# description: direnv with nix-direnv
{
  ...
}:
{
  programs.direnv = {
    enable = true;
    silent = true;
    nix-direnv.enable = true;
  };
}
