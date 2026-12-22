# Import on the machine running the backup, independently of Prometheus.
{ config, lib, ... }:
let
  metricsDir = "/var/lib/rustic-metrics";
in
{
  services.prometheus.exporters.node = {
    enable = true;
    listenAddress = "127.0.0.1";
    enabledCollectors = [
      "systemd"
      "textfile"
    ];
    extraFlags = [
      "--collector.disable-defaults"
      "--collector.systemd.unit-include=^(rustic|postgresqlBackup)-tranquil-pds[.]service$"
      "--collector.textfile.directory=${metricsDir}"
    ];
  };

  # Only publish a timestamp after Rustic exits successfully. The oneshot's
  # strict filesystem protection and umask also apply to ExecStartPost.
  systemd.services.rustic-tranquil-pds = {
    serviceConfig.StateDirectory = "rustic-metrics";
    postStart = ''
      file=${metricsDir}/tranquil-pds.prom
      cat > "$file.tmp" <<EOF
      # HELP rustic_last_success_timestamp_seconds Unix timestamp of the last successful Rustic backup.
      # TYPE rustic_last_success_timestamp_seconds gauge
      rustic_last_success_timestamp_seconds{backup="tranquil-pds"} $(date +%s)
      EOF
      chmod 0644 "$file.tmp"
      mv "$file.tmp" "$file"
    '';
  };

  environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
    "/persist".directories = [ metricsDir ];
  };
}
