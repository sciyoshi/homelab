{ pkgs, config, ... }:
let
  photosLocation = "/media/data/immich";
  postgres = config.services.postgresql.package;
  dump = "/run/rustic-immich/immich.dump";
  environment = {
    DB_HOSTNAME = "host.docker.internal";
    DB_USERNAME = "immich";
    DB_DATABASE_NAME = "immich";
    DB_PASSWORD = "immich";
    IMMICH_SERVER_URL = "http://immich_server:2283";
    IMMICH_MACHINE_LEARNING_URL = "http://immich_machine_learning:3003";
    REDIS_HOSTNAME = "host.docker.internal";
  };
in
{
  sops.templates.immich_env.content = ''
    REDIS_PASSWORD=${config.sops.placeholder.redis_password}
  '';

  # Keep the nightly local dump of all databases independent.
  homelab.rustic.backups.immich = {
    repository = "primary";
    schedule = "*-*-* *:10:00";
    paths = [
      dump
      "${photosLocation}/profile"
    ];
  };

  systemd.services.rustic-immich = {
    after = [ "postgresql.service" ];
    serviceConfig = {
      RuntimeDirectory = "rustic-immich";
      RuntimeDirectoryMode = "0700";
    };
    preStart = ''
      set -eu
      ${pkgs.util-linux}/bin/mountpoint -q /media/data
      test -f ${photosLocation}/profile/.immich
      # Root owns the output. Only the dump process needs peer authentication.
      ${pkgs.util-linux}/bin/setpriv --reuid=postgres --regid=postgres --init-groups --reset-env \
        ${postgres}/bin/pg_dump --format=custom --compress=0 --dbname=immich > ${dump}
      ${postgres}/bin/pg_restore --file=/dev/null ${dump}
    '';
  };

  homelab.rustic.backups.immich-media = {
    repository = "archive";
    schedule = "*-*-* 03:10:00";
    paths = [
      "${photosLocation}/library"
      "${photosLocation}/upload"
      "${photosLocation}/encoded-video"
    ];
    # Immich stores some motion-photo originals alongside generated transcodes.
    globs = [
      "**/library/**"
      "**/upload/**"
      "**/encoded-video/.immich"
      "**/encoded-video/**/*-MP.mp4"
    ];
  };

  systemd.services.rustic-immich-media = {
    # Pair each archive run with a fresh, independently restorable hot dump.
    requires = [ "rustic-immich.service" ];
    after = [ "rustic-immich.service" ];
    preStart = ''
      set -eu
      ${pkgs.util-linux}/bin/mountpoint -q /media/data
      for directory in library upload encoded-video; do
        test -f "${photosLocation}/$directory/.immich"
      done
    '';
  };

  virtualisation.oci-containers.containers = {
    immich_server = {
      image = "ghcr.io/immich-app/immich-server:release";
      extraOptions = [
        "--network=immich-bridge"
        "--add-host=host.docker.internal:host-gateway"
        "--pull=always"
      ];

      volumes = [
        "${photosLocation}:/usr/src/app/upload"
      ];

      environmentFiles = [ "${config.sops.templates.immich_env.path}" ];
      environment = environment;

      ports = [ "2283:2283" ];

      autoStart = true;
    };

    immich_machine_learning = {
      image = "ghcr.io/immich-app/immich-machine-learning:release";
      extraOptions = [
        "--network=immich-bridge"
        "--add-host=host.docker.internal:host-gateway"
        "--pull=always"
      ];

      environmentFiles = [ "${config.sops.templates.immich_env.path}" ];
      environment = environment;

      volumes = [
        "${photosLocation}:/usr/src/app/upload"
        "model-cache:/cache"
      ];

      autoStart = true;
    };
  };

  systemd.services.init-immich-network = {
    description = "Create the network bridge for immich.";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      # Put a true at the end to prevent getting non-zero return code, which will
      # crash the whole service.
      check=$(${pkgs.podman}/bin/podman network ls | grep "immich-bridge" || true)
      if [ -z "$check" ];
        then ${pkgs.podman}/bin/podman network create immich-bridge
        else echo "immich-bridge already exists in podman"
      fi
    '';
  };

  services.nginx.virtualHosts."immich.sciyoshi.com" = {
    forceSSL = true;
    enableACME = true;
    acmeRoot = null;
    locations."/" = {
      proxyPass = "http://localhost:2283";
      extraConfig = ''
        client_max_body_size 0;
        proxy_max_temp_file_size 96384m;
      '';
    };
  };
}
