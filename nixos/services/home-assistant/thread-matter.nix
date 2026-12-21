{ config, lib, ... }:
let
  otbr = config.services.openthread-border-router;
  # Use the first Thread backbone for Matter discovery and LAN firewall rules.
  lan = builtins.head otbr.backboneInterfaces;
in
{
  nixpkgs.overlays = [
    (import ../../../overlays/matter-server.nix)
  ];

  services.openthread-border-router = {
    enable = true;
    rest.listenAddress = "127.0.0.1";
    rest.listenPort = 5583;
  };

  services.matter-server = {
    enable = true;
    extraArgs = {
      listen-address = "127.0.0.1";
      primary-interface = lan;
    };
  };

  # Use a stable owner for the impermanence bind mount instead of DynamicUser's
  # /var/lib/private state directory and transient UID.
  users.groups.matter-server = { };
  users.users.matter-server = {
    isSystemUser = true;
    group = "matter-server";
  };
  systemd.services.matter-server = {
    wants = [ "bluetooth.service" ];
    after = [ "bluetooth.service" ];
    serviceConfig = {
      DynamicUser = lib.mkForce false;
      User = "matter-server";
      Group = "matter-server";
    };
  };

  # Discovery and Matter traffic on the LAN; DNS and Matter from the Thread mesh.
  # OTBR enables IPv6 forwarding. Its REST API and Matter's WebSocket stay local.
  networking.firewall.interfaces = {
    "${lan}".allowedUDPPorts = [
      5353
      5540
    ];
    "${otbr.interfaceName}".allowedUDPPorts = [
      53
      5353
      5540
    ];
  };

  environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
    "/persist".directories = [
      # Thread network keys and Matter fabric credentials must survive rollback.
      {
        directory = "/var/lib/thread";
        mode = "0700";
      }
      {
        directory = "/var/lib/matter-server";
        user = "matter-server";
        group = "matter-server";
        mode = "0700";
      }
    ];
  };
}
