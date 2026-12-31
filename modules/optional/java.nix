# description: Java (Temurin 21)
{
  pkgs,
  ...
}:
{
  programs.java = {
    enable = true;
    package = pkgs.temurin-bin-21;
    # package = pkgs.jdk25;
  };
}
