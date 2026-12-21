{ lib, ... }:
{
  networking.firewall.checkReversePath = lib.mkDefault "loose";
  networking.networkmanager.enable = true;
  networking.networkmanager.dns = "systemd-resolved";
  networking.networkmanager.wifi.powersave = lib.mkDefault false;
  services.resolved.enable = true;

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  services.tailscale = {
    enable = true;
    # Allow the desktop tray to switch accounts and manage the connection.
    extraSetFlags = [ "--operator=sciyoshi" ];
  };
}
