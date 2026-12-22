{
  virtualisation.oci-containers.containers = {
    frigate = {
      image = "ghcr.io/blakeblackshear/frigate:stable";
      pull = "always";
      privileged = true;
      devices = [
        "/dev/bus/usb:/dev/bus/usb"
        "nvidia.com/gpu=all"
      ];
      extraOptions = [
        "--shm-size=512m"
        "--mount=type=tmpfs,target=/tmp/cache,tmpfs-size=1000000000"
      ];

      volumes = [
        "/media/local/frigate:/media/frigate"
        "/home/sciyoshi/frigate-config:/config"
        "/etc/localtime:/etc/localtime:ro"
      ];

      environment = {
        FRIGATE_RTSP_PASSWORD = "password";
      };

      ports = [
        "5000:5000"
        "8554:8554"
        "8555:8555/tcp"
        "8555:8555/udp"
      ];
    };
  };
}
