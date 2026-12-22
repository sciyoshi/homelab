{
  lib,
  pkgs,
  config,
  ...
}:
{
  sops.secrets.redis_password = { };
  services.redis.servers = {
    immich = {
      enable = true;
      openFirewall = true;
      port = 6379;
      bind = null;
      requirePassFile = config.sops.secrets.redis_password.path;
    };
  };

  services.mysql = {
    enable = true;
    package = pkgs.mysql84;
  };

  services.mysqlBackup = {
    enable = true;
    location = "/media/local/backup/mysql";
  };

  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_16;
    enableTCPIP = true;
    extensions = [
      pkgs.postgresql16Packages.pgvector
      pkgs.postgresql16Packages.vectorchord
    ];
    settings.shared_preload_libraries = "vchord.so";
    authentication = lib.mkForce ''
      local all  all           peer
      host  all  all 0.0.0.0/0 scram-sha-256
    '';
  };

  services.postgresqlBackup = {
    enable = true;
    location = "/media/local/backup/postgresql";
    compression = "none";
  };

  networking.firewall.allowedTCPPorts = [
    5432
    6379
  ];
}
