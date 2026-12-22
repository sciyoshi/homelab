{
  config,
  lib,
  pkgs,
  ...
}:
let
  dataDir = "/var/lib/${config.systemd.services.vaultwarden.serviceConfig.StateDirectory}";
  database = "${dataDir}/db.sqlite3";
  runtimeDir = "rustic-vaultwarden";
  snapshot = "/run/${runtimeDir}/db.sqlite3";
  attachments = "/run/${runtimeDir}/attachments";
  sqlite = "${pkgs.sqlite}/bin/sqlite3";
in
{
  services.vaultwarden = {
    enable = true;
    config.rocketPort = 19317;
  };

  environment.persistence."/persist".directories = [ dataDir ];

  homelab.rustic.backups.vaultwarden = {
    repository = "primary";
    schedule = "hourly";
    paths = [
      snapshot
      attachments
    ];
  };

  # Take an online copy including committed WAL changes on every attempt.
  # The database and attachments share a root-only tmpfs staging directory
  # until upload finishes. Recheck /run capacity as attachments grow.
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

      # Freeze the small attachment tree before upload. A concurrent deletion
      # must fail this run if the SQLite copy still references the file.
      cd /run/${runtimeDir}
      cp -R --preserve=timestamps ${lib.escapeShellArg "${dataDir}/attachments"} .
      missing=$(${sqlite} -batch -bail -readonly db.sqlite3 "
        SELECT count(*) FROM (
          SELECT 'attachments/' || cipher_uuid || '/' || id, file_size FROM attachments
          EXCEPT
          SELECT name, length(data) FROM fsdir('attachments') WHERE typeof(data) = 'blob'
        );")
      if [ "$missing" != 0 ]; then
        echo "Vaultwarden backup has $missing missing or wrong-sized attachments" >&2
        exit 1
      fi
    '';
  };
}
