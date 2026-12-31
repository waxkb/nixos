# description: GnuPG agent with SSH support
{
  ...
}:
{
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };
}
