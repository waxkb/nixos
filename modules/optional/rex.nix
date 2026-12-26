{
  pkgs,
  inputs,
  ...
}:
{
  imports = [ inputs.rex.nixosModules.default ];
  services.rex.enable = true;
  users.users.dev = {
    isNormalUser = true;
    extraGroups = [ "rex" ];
  };

  environment.systemPackages = [
    inputs.rex-rune.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  nix.settings = {
    extra-substituters = [ "https://rex-rune.cachix.org" ];
    extra-trusted-public-keys = [
      "rex-rune.cachix.org-1:a4YAUumUdnqntmKL5x1x7tg5v6JQ7Th2S8oBIZlO71E="
    ];
  };
}
