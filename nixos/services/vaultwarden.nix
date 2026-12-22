{
  config,
  lib,
  pkgs,
  ...
}:
let
  dataDir = config.systemd.services.backup-vaultwarden.environment.DATA_FOLDER;
  database = "${dataDir}/db.sqlite3";
  runtimeDir = "rustic-vaultwarden";
  snapshot = "/run/${runtimeDir}/db.sqlite3";
  sqlite = "${pkgs.sqlite}/bin/sqlite3";
in
{
  services.vaultwarden = {
    enable = true;
    config.rocketPort = 19317;
    backupDir = "/media/local/backup/vaultwarden";
  };

  environment.persistence."/persist".directories = [ dataDir ];

  services.borgbackup.jobs.vaultwarden = {
    paths = config.services.vaultwarden.backupDir;
    encryption.mode = "repokey";
    encryption.passCommand = "cat ${config.sops.secrets.borg_passphrase.path}";
    environment.BORG_RSH = "ssh -o 'StrictHostKeyChecking=no' -i ${config.sops.secrets.borg_private_key.path}";
    repo = "borg@alpha.sciyoshi.com:.";
    compression = "auto,zstd";
    startAt = "daily";
    prune.keep = {
      daily = 7;
      weekly = 4;
      monthly = -1;
    };
  };

  homelab.rustic.backups.vaultwarden = {
    repository = "primary";
    schedule = "hourly";
    paths = [ snapshot ];
  };

  # Take an online copy including committed WAL changes on every attempt.
  # The nightly local backup also copies files and can contain an older DB.
  systemd.services.rustic-vaultwarden = {
    unitConfig.RequiresMountsFor = [ dataDir ];
    serviceConfig = {
      RuntimeDirectory = runtimeDir;
      RuntimeDirectoryMode = "0700";
    };
    preStart = ''
      set -eu
      test -s ${lib.escapeShellArg database}
      ${sqlite} -batch -bail -readonly -cmd '.timeout 10000' ${lib.escapeShellArg database} \
        ".backup '${snapshot}'"
      test -s ${snapshot}
      result=$(${sqlite} -batch -bail -readonly ${snapshot} \
        'SELECT 1 FROM users LIMIT 0; SELECT 1 FROM ciphers LIMIT 0; PRAGMA integrity_check;')
      if [ "$result" != ok ]; then
        echo "Vaultwarden SQLite backup failed integrity_check" >&2
        exit 1
      fi
    '';
  };
}
