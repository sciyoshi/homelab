{ pkgs, lib, ... }:
{
  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 3;

  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [
      "/"
      "/srv/data"
    ];
  };

  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.supportedFilesystems = [
    "ntfs"
    "btrfs"
  ];
  time.hardwareClockInLocalTime = true;

  boot.kernelParams = lib.mkMerge [
    (lib.mkBefore [
      "drm.edid_firmware=DP-3:edid/MonitorEDID.bin"
      "video=DP-3:e"
    ])
    [ "hid_apple.fnmode=2" ]
  ];
  hardware.firmware = [
    (pkgs.runCommand "edid-firmware" { } ''
      mkdir -p $out/lib/firmware/edid
      cp ${./edid.bin} $out/lib/firmware/edid/MonitorEDID.bin
    '')
  ];

  # ZG-808Z (CC2652P1): Koenkk OpenThread RCP 2025.3.1, dedicated to Thread.
  # The ConBee II remains the ZHA radio. See README.md for firmware and pairing.
  services.openthread-border-router = {
    backboneInterfaces = [ "enp5s0" ];
    radio = {
      device = "/dev/serial/by-id/usb-1a86_USB_Serial-if00-port0";
      baudRate = 460800;
      flowControl = false;
      # Release the CH340 control lines so the RCP can leave reset/bootloader mode.
      urlQueryString = "uart-init-deassert";
    };
  };
  services.matter-server.extraArgs.bluetooth-adapter = 0;
}
