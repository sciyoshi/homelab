{ config, modulesPath, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  # OVH boots this VPS in BIOS mode. Keep an ESP for recovery via UEFI.
  boot.loader.grub = {
    enable = true;
    device = config.disko.devices.disk.main.device;
    efiSupport = true;
    efiInstallAsRemovable = true;
    configurationLimit = 5;
  };
  boot.initrd.availableKernelModules = [
    "virtio_pci"
    "virtio_scsi"
    "sd_mod"
  ];
  boot.kernelParams = [
    "console=tty0"
    "console=ttyS0,115200n8"
  ];
  zramSwap.enable = true;
  services.qemuGuest.enable = true;
}
