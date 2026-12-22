{ config, lib, ... }:
let
  inherit (config.homelab.monitoring) exporterIP;
  node = config.services.prometheus.exporters.node;
  comin = config.services.comin.exporter;
  ports = {
    comin-metrics = comin.port;
    node-metrics = node.port;
  };
in
{
  options.homelab.monitoring.exporterIP = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Tailscale IPv4 address for the Comin and Node Exporter listeners.";
  };

  config = lib.mkMerge [
    {
      services.prometheus.exporters.node = {
        enable = true;
        listenAddress = "127.0.0.1";
        enabledCollectors = [
          "cpu"
          "diskstats"
          "filesystem"
          "loadavg"
          "meminfo"
          "netdev"
          "pressure"
          "stat"
        ];
        extraFlags = [
          "--collector.disable-defaults"
          # Root covers /home, /nix and /persist on the same Btrfs filesystem.
          "--collector.filesystem.mount-points-include=^/($|boot$|media/[^/]+$|srv/data$)"
          "--collector.netdev.device-exclude=^(lo|veth.*|podman.*|br-.*|docker.*)$"
        ];
      };
    }
    (lib.mkIf (exporterIP != null) {
      # Exporters can start on loopback before tailscale0 has its address.
      systemd.sockets = lib.mapAttrs (_: port: {
        wantedBy = [ "sockets.target" ];
        listenStreams = [ "${exporterIP}:${toString port}" ];
        socketConfig.FreeBind = true;
      }) ports;
      systemd.services = lib.mapAttrs (_: port: {
        serviceConfig = {
          DynamicUser = true;
          ExecStart = "${config.systemd.package}/lib/systemd/systemd-socket-proxyd 127.0.0.1:${toString port}";
        };
      }) ports;
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = lib.attrValues ports;
    })
  ];
}
