pkgs:
let
  inherit (pkgs) lib;
  # Keep expectations independent of the jobs so a removed job cannot silently
  # drop its missing-timestamp alert. The flake checks compare both lists.
  hourlyMinutes = 90;
  hourly = [
    {
      host = "koi";
      name = "tranquil-pds";
      extraUnits = [ "postgresqlBackup-tranquil-pds" ];
    }
    {
      host = "koi";
      name = "tangled-knot";
    }
    {
      host = "scilo";
      name = "immich";
    }
    {
      host = "scilo";
      name = "vaultwarden";
    }
  ];
  archiveHours = 36;
  archive = {
    host = "scilo";
    name = "immich-media";
  };

  jobs = hourly ++ [ archive ];
  pattern = names: lib.concatMapStringsSep "|" lib.escapeRegex names;
  units = job: [ "rustic-${job.name}" ] ++ (job.extraUnits or [ ]);
  unitPattern = targets: "(${pattern (lib.concatMap units targets)})[.]service";

  timestamp = "rustic_last_success_timestamp_seconds";
  # absent() needs an exact label pair for every expected series.
  series = job: ''${timestamp}{host="${job.host}",backup="${job.name}"}'';
  hourlyAge = "time() - ${timestamp}{backup=~${
    builtins.toJSON (pattern (map (job: job.name) hourly))
  }}";
  archiveAge = "time() - ${series archive}";
  hourlySeconds = hourlyMinutes * 60;
  archiveSeconds = archiveHours * 3600;
in
{
  inherit
    jobs
    hourlyAge
    archiveAge
    hourlySeconds
    archiveSeconds
    ;
  unitsFor = host: unitPattern (builtins.filter (job: job.host == host) jobs);

  rules = pkgs.replaceVars ./rules.yml.in {
    inherit hourlyAge archiveAge;
    hourlyUnits = builtins.toJSON (unitPattern hourly);
    hourlyMissing = lib.concatMapStringsSep " or " (job: "absent(${series job})") hourly;
    hourlyMinutes = toString hourlyMinutes;
    hourlySeconds = toString hourlySeconds;
    archiveHost = archive.host;
    archiveName = archive.name;
    archiveMissing = "absent(${series archive})";
    archiveHours = toString archiveHours;
    archiveSeconds = toString archiveSeconds;
  };
}
