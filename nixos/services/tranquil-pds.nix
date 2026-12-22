{ config, lib, ... }:
let
  pds = config.services.tranquil-pds;
  dumpUnit = "postgresqlBackup-${pds.user}";
  dump = "${config.services.postgresqlBackup.location}/${pds.user}.sql";
in
{
  imports = [ ./pds-https.nix ];

  sops.secrets.tranquil_env.restartUnits = [ "tranquil-pds.service" ];
  sops.secrets.resend_api_key = { };
  # Tranquil validates the SMTP username and password as a pair. Supply both
  # at runtime so the TOML can be validated without the API key at build time.
  sops.templates.tranquil_smtp_env = {
    content = ''
      MAIL_SMARTHOST_USERNAME=resend
      MAIL_SMARTHOST_PASSWORD=${config.sops.placeholder.resend_api_key}
    '';
    restartUnits = [ "tranquil-pds.service" ];
  };

  services.tranquil-pds = {
    enable = true;
    database.createLocally = true;
    environmentFiles = [
      config.sops.secrets.tranquil_env.path
      config.sops.templates.tranquil_smtp_env.path
    ];
    settings = {
      server = {
        host = "127.0.0.1";
        trusted_proxy_count = 1;
        enable_caddy_on_demand_tls = false;
        invite_code_required = true;
        max_blob_size = 100 * 1024 * 1024;
      };
      database = {
        min_connections = 2;
        max_connections = 20;
      };
      email.smarthost = {
        host = "smtp.resend.com";
        port = 465;
        tls = "implicit";
      };
    };
  };

  # NixOS creates the local database with the same name as the PDS role.
  # Let the Rustic service request a new dump on every run, including manual retries.
  services.postgresqlBackup = {
    enable = true;
    databases = [ pds.user ];
    compression = "none";
    pgdumpOptions = ""; # Restore into the empty database created by NixOS.
    startAt = [ ];
  };
  systemd.services.${dumpUnit} = {
    requires = [ "postgresql-setup.service" ];
    after = [ "postgresql-setup.service" ];
  };

  # Only the uploaded snapshot survives root rollback. Tranquil stays online,
  # so a blob deleted after pg_dump can be missing when Rustic reads the files.
  homelab.rustic.backups.tranquil-pds = {
    repository = "primary";
    extraUnits = [ dumpUnit ];
    paths = [
      dump
      pds.dataDir
    ];
  };
  systemd.services.rustic-tranquil-pds = {
    requires = [ "${dumpUnit}.service" ];
    after = [ "${dumpUnit}.service" ];
    preStart = ''
      test -s ${lib.escapeShellArg dump}
      test -d ${lib.escapeShellArg pds.settings.storage.path}
    '';
  };

  systemd.services.tranquil-pds = {
    # The setup unit creates the database and peer-authenticated role.
    requires = [ "postgresql-setup.service" ];
    after = [ "postgresql-setup.service" ];
    restartTriggers = [ config.environment.etc."tranquil-pds/config.toml".source ];

    # On first activation the persistent mount can hide directories that
    # tmpfiles already created. ReadWritePaths needs blobs before ExecStart.
    serviceConfig = {
      StateDirectory = lib.mkForce [
        "tranquil-pds"
        "tranquil-pds/blobs"
        "tranquil-pds/store"
      ];
      StateDirectoryMode = "0750";
    };
  };

  environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
    "/persist".directories = [
      {
        directory = pds.dataDir;
        inherit (pds) user group;
        mode = "0750";
      }
      {
        directory = "/var/lib/postgresql";
        user = "postgres";
        group = "postgres";
        mode = "0700";
      }
    ];
  };
}
