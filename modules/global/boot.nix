{ ... }:
{
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 0;

  # Disk controllers needed in stage-1 on every supported machine. Host
  # hardware modules (and the installer-generated hardware.nix) only add
  # CPU/GPU/laptop specifics on top of this.
  boot.initrd.availableKernelModules = [
    "ahci"
    "ehci_pci"
    "nvme"
    "sd_mod"
    "sdhci_pci"
    "usb_storage"
    "usbhid"
    "xhci_pci"
  ];

  systemd.services.systemd-udev-settle.enable = false;
  services.journald.settings.Journal = {
    SystemMaxUse = "50M";
    RuntimeMaxUse = "20M";
  };
}
