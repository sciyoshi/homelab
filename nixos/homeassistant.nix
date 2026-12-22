{
  virtualisation.oci-containers.containers.homeassistant = {
    volumes = [
      "/var/lib/home-assistant:/config"
      "/run/dbus:/run/dbus:ro"
    ];
    image = "ghcr.io/home-assistant/home-assistant:latest";

    pull = "always";
    networks = [ "host" ];
    capabilities = {
      NET_ADMIN = true;
      NET_RAW = true;
    };

    environment = {
      TZ = "America/Montreal";
    };
  };

  networking.firewall.allowedTCPPorts = [ 8123 ];
}
