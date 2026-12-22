# Import on the machine running the backup, independently of Prometheus.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  backups = config.homelab.rustic.backups;
  targets = import ./backup-targets.nix pkgs { ${config.networking.hostName} = backups; };
  metricsDir = "/var/lib/rustic-metrics";
in
{
  services.prometheus.exporters.node = {
    enabledCollectors = [
      "systemd"
      "textfile"
    ];
    extraFlags = [
      "--collector.systemd.unit-include=^${targets.unitPattern}$"
      "--collector.textfile.directory=${metricsDir}"
    ];
  };

  # Only publish a timestamp after Rustic exits successfully. The oneshot's
  # strict filesystem protection and umask also apply to ExecStartPost.
  systemd.services = lib.mapAttrs' (
    name: _:
    lib.nameValuePair "rustic-${name}" {
      serviceConfig.StateDirectory = "rustic-metrics";
      postStart = ''
        file=${metricsDir}/${name}.prom
        cat > "$file.tmp" <<EOF
        # HELP rustic_last_success_timestamp_seconds Unix timestamp of the last successful Rustic backup.
        # TYPE rustic_last_success_timestamp_seconds gauge
        rustic_last_success_timestamp_seconds{backup="${name}"} $(date +%s)
        EOF
        chmod 0644 "$file.tmp"
        mv "$file.tmp" "$file"
      '';
    }
  ) backups;

  environment.persistence = lib.mkIf (config.fileSystems ? "/persist") {
    "/persist".directories = [ metricsDir ];
  };
}
