{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.homelab.rustic;
  repository = types.submodule {
    options = {
      profile = mkOption {
        type = types.path;
        description = "Public Rustic TOML profile for this repository.";
      };
      environmentFile = mkOption {
        type = types.externalPath;
        description = "Root-only systemd environment file with S3 credentials and RUSTIC_PASSWORD.";
      };
    };
  };
  backup = types.submodule {
    options = {
      repository = mkOption {
        type = types.enum (builtins.attrNames cfg.repositories);
        description = "Name of the Rustic repository.";
      };
      paths = mkOption {
        type = types.nonEmptyListOf types.externalPath;
        description = "Absolute paths to include together in each snapshot.";
      };
      globs = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Optional Rustic --glob patterns for files under the source paths.";
      };
      excludeIfPresent = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Skip directories containing any of these marker files.";
      };
      # One schedule drives both the systemd calendar and the alert deadline.
      minute = mkOption {
        type = types.ints.between 0 59;
        default = 0;
        description = "Minute of the hour at which to run.";
      };
      hour = mkOption {
        type = types.nullOr (types.ints.between 0 23);
        default = null;
        description = "Local hour for a daily backup. Omit for an hourly backup.";
      };
      extraUnits = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Additional systemd services to monitor for failures, without .service.";
      };
    };
  };

  # A job name is also its snapshot label. Submit all absolute paths in one
  # snapshot so recovery can use a single ID.
  pad = n: lib.fixedWidthString 2 "0" (toString n);
  backupService =
    name: job:
    let
      filters =
        lib.concatMap (glob: [
          "--glob"
          glob
        ]) job.globs
        ++ lib.concatMap (marker: [
          "--exclude-if-present"
          marker
        ]) job.excludeIfPresent;
    in
    lib.nameValuePair "rustic-${name}" {
      description = "Back up ${name} to Rustic repository ${job.repository}";
      startAt =
        if job.hour == null && job.minute == 0 then
          "hourly"
        else
          "*-*-* ${if job.hour == null then "*" else pad job.hour}:${pad job.minute}:00";
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      unitConfig.RequiresMountsFor = job.paths;
      environment = {
        AWS_EC2_METADATA_DISABLED = "true";
        AWS_CONFIG_FILE = "/dev/null";
        AWS_SHARED_CREDENTIALS_FILE = "/dev/null";
      };
      serviceConfig = {
        Type = "oneshot";
        EnvironmentFile = cfg.repositories.${job.repository}.environmentFile;
        CacheDirectory = "rustic";
        CacheDirectoryMode = "0700";
        UMask = "0077";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        PrivateTmp = true;
      };
      script = ''
        set -eu
        : "''${AWS_ACCESS_KEY_ID:?}" "''${AWS_SECRET_ACCESS_KEY:?}" "''${RUSTIC_PASSWORD:?}"
        for source in ${lib.escapeShellArgs job.paths}; do
          if ! test -r "$source"; then
            echo "Missing or unreadable backup source: $source" >&2
            exit 1
          fi
        done
        exec ${lib.getExe pkgs.rustic} -P ${lib.escapeShellArg "/etc/rustic/${job.repository}"} \
          --cache-dir "$CACHE_DIRECTORY" --no-progress backup \
          --label ${lib.escapeShellArg name} ${lib.escapeShellArgs (filters ++ job.paths)}
      '';
    };
in
{
  options.homelab.rustic = {
    repositories = mkOption {
      type = types.attrsOf repository;
      default = { };
      description = "Rustic profiles shared by the backup jobs on this host.";
    };
    backups = mkOption {
      type = types.attrsOf backup;
      default = { };
      description = "Scheduled backups keyed by snapshot label.";
    };
  };

  config = {
    environment.etc = lib.mapAttrs' (
      name: repo: lib.nameValuePair "rustic/${name}.toml" { source = repo.profile; }
    ) cfg.repositories;
    systemd.services = lib.mapAttrs' backupService cfg.backups;
  };
}
