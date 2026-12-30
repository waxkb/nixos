# Apple (mid-2012 MacBookPro9,1 / 10,1) bootstrap variant: shares the live
# ISO's hardware module so b43 Wi-Fi firmware and the firmware-friendly
# systemd-boot fallback are present before the first deploy.
{ ... }:
{
  imports = [
    ./bootstrap.nix
    ../hardware/macbook.nix
  ];
}
