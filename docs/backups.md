# Rustic backups and restores

Run recovery commands on `sci` from the checkout root. Keep restored data
private and test in isolation. Use [monitoring](monitoring.md) to investigate
missed jobs. Each [scheduled job](../nixos/modules/rustic/default.nix)
automatically supplies its alert and dashboard configuration.

| Host | Snapshot label | Restore procedure |
| --- | --- | --- |
| sci | `personal` | [Files and projects](#personal-backups-on-sci) |
| sci | `services` | [Home automation and pairing state](#service-backups-on-sci) |
| koi | `tranquil-pds` | [PostgreSQL, blobs and store](#verify-a-pds-restore-on-sci) |
| koi | `tangled-knot` | [Repositories, LFS and keys](koi.md#tangled-knot) |
| scilo | `vaultwarden` | [Database and attachments](#verify-a-vaultwarden-restore-on-sci) |
| scilo | `immich` and `immich-media` | [Metadata and originals](#verify-an-immich-restore) |

The shared [primary profile](../nixos/modules/rustic/primary.toml) uses BHS
Standard at `sciyoshi-rustic-hot/primary/`. Clients deduplicate across the
repository. Give each host its own OVH credentials. Every host with read
access and the repository password can decrypt every snapshot. Keep the
password and a working SOPS recovery identity offline.

## Enable backups on koi

1. The primary repository is initialized. Reuse its existing password.
   A 403 when listing snapshots can mean that the caller can list the
   bucket but cannot read another user's objects. Check access before
   attempting any writes.
2. In [OVH Object Storage Policy Users](https://github.com/ovh/docs/blob/develop/pages/storage_and_backup/object_storage/s3_identity_and_access_management/guide.en-ie.md),
   download any existing policy for `rustic-koi` and review it before importing
   the [writer policy](../nixos/modules/rustic/primary-writer.json). It grants
   bucket-wide listing and read/write access under `primary/`. It denies
   object deletion there. Overwrites remain possible. Use separate credentials
   for maintenance.
3. Use `sops edit secrets/koi-rustic.env` to update the encrypted dotenv file with
   `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and `RUSTIC_PASSWORD`, one
   assignment per line. Use the same repository password as on sci. The
   creation rule uses the koi and sci recipients. Stage only the encrypted
   file. On activation SOPS installs it at `/run/secrets/rustic_primary_env`.
   `OVH_USER_ID` is for administration. Rustic uses the two S3 keys.
4. After deploying the reviewed configuration, trigger a backup on
   koi and inspect both units.

```sh
sudo systemctl start rustic-tranquil-pds.service
systemctl list-timers rustic-tranquil-pds.timer
sudo journalctl -u postgresqlBackup-tranquil-pds -u rustic-tranquil-pds -n 60
```

[Each PDS backup](../nixos/services/tranquil-pds.nix) requires a fresh dump.
The live backup can miss blobs deleted between the dump and upload.
Check the [Knot backup](koi.md#tangled-knot) separately.

## Verify a PDS restore on sci

From the checkout root, use the recovery identity on sci to load koi's
credentials for each command. Choose a snapshot ID from the list to keep
the database and files together.

```sh
export profile="$PWD/nixos/modules/rustic/primary"
sops exec-env secrets/koi-rustic.env \
  'rustic -P "$profile" --no-cache snapshots --filter-host koi --filter-label tranquil-pds'
read -r snapshot_id
dest=$(mktemp -d)
export snapshot_id dest
sops exec-env secrets/koi-rustic.env \
  'rustic -P "$profile" --no-cache restore --no-ownership "$snapshot_id" "$dest"'
```

For independent reads using `rustic-sci`, merge the
[read statement](../nixos/modules/rustic/primary-reader.json) into that user's
existing OVH policy, preserving its bucket listing and other permissions.
Verify with `rustic -P "$profile" --no-cache check --read-data` under sci's
own credentials. This statement grants no delete access.

Use a disposable PostgreSQL 18 instance isolated from production, with a
`tranquil-pds` role and an empty database of the same name owned by it.
As its database administrator run
`psql -X -v ON_ERROR_STOP=1 -d tranquil-pds -f "$dest/var/backup/postgresql/tranquil-pds.sql"`.
Restore `$dest/var/lib/tranquil-pds` with the correct service ownership
before starting the isolated PDS. Use the matching original
[`tranquil_env`](koi.md#tranquil-pds). Block outbound traffic during the
exercise and verify a known record and its blob before relying on backups.

## Enable backups on scilo

[Vaultwarden](../nixos/services/vaultwarden.nix) takes an online SQLite copy
and checks the attachment tree against the database. Retry if a deletion
raced the copy. Check free space in `/run` as attachments grow.

Rustic excludes Send files and RSA keys. The retired local job no longer
refreshes `/media/local/backup/vaultwarden`. Older OVH snapshots such as
`ffe71b07` cover only the database.

1. Review any existing policy for `rustic-scilo` before importing
   [scilo-writer.json](../nixos/modules/rustic/scilo-writer.json) in OVH.
   It allows listing both buckets and reading and writing hot `primary/`,
   hot `archive/` and cold `archive/`. It denies object deletion in these
   prefixes. Overwrites remain possible.
2. Run `sops edit secrets/scilo-rustic.env` with scilo's
   `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and the existing primary
   `RUSTIC_PASSWORD`. Only scilo's native PQ age identity at
   `/persist/var/lib/sops-nix/key.txt` and the recovery identity on sci
   receive this file. Scilo still imports its SSH key for `secrets.yaml`.
3. After deploying, run on scilo and check the first upload.

```sh
sudo systemctl start rustic-vaultwarden.service
systemctl list-timers rustic-vaultwarden.timer
sudo journalctl -u rustic-vaultwarden -n 30
```

## Verify a Vaultwarden restore on sci

From the checkout root, choose a snapshot ID from the filtered list.
Restore to a private temporary directory and check the database offline.

```sh
export profile="$PWD/nixos/modules/rustic/primary"
sops exec-env secrets/scilo-rustic.env \
  'rustic -P "$profile" --no-cache snapshots --filter-host scilo --filter-label vaultwarden'
read -r snapshot_id
dest=$(mktemp -d)
export snapshot_id dest
sops exec-env secrets/scilo-rustic.env \
  'rustic -P "$profile" --no-cache restore --no-ownership "$snapshot_id" "$dest"'
export restored="$dest/run/rustic-vaultwarden"
nix shell .#nixosConfigurations.scilo.pkgs.sqlite.bin -c sh -c \
  'cd "$restored" && test -d attachments && exec sqlite3 -readonly -bail db.sqlite3' <<'SQL'
SELECT 1 FROM users LIMIT 0;
SELECT 1 FROM ciphers LIMIT 0;
PRAGMA integrity_check;
SELECT count(*) FROM (
  SELECT 'attachments/' || cipher_uuid || '/' || id, file_size FROM attachments
  EXCEPT
  SELECT name, length(data) FROM fsdir('attachments') WHERE typeof(data) = 'blob'
);
SQL
```

Expect `ok` and `0` missing or wrong-sized attachments. Treat the restored
files as sensitive and remove the
temporary directory after testing. For live recovery, stop Vaultwarden,
preserve the old attachment tree, database and WAL and SHM files together,
and install the verified database and matching `attachments/` directory under
`/var/lib/bitwarden_rs/` as `vaultwarden:vaultwarden` with mode `0600` on
files and `0700` on directories. Keep the old sidecars out of the restored
directory before restarting Vaultwarden.

## Immich on scilo

The [Immich module](../nixos/immich.nix) backs up metadata and media separately.
Scilo still dumps all PostgreSQL databases to `/media/local/backup/postgresql`
nightly. The two Borg jobs to Misaki have been retired. Only the Immich
database goes to OVH from this PostgreSQL instance.

| Label | Schedule on scilo | Contents and destination |
| --- | --- | --- |
| `immich` | Hourly at minute 10 | Fresh PostgreSQL 16 dump and `profile/` in BHS Standard `primary/` |
| `immich-media` | Daily at 03:10 | Original photos and videos in Paris Deep Archive, with Rustic metadata mirrored in BHS Standard under `archive/` |

A media run requires a successful hot backup first. Keep enough space
in `/run` for the uncompressed database dump. For recovery, use the hourly
snapshot taken just before the media run. Immich stays online, so files can
change and a newer dump can reference uploads absent from the archive.
Include sidecars and motion clips from `encoded-video/` in restore tests.
Regenerate ordinary transcodes and thumbnails.

### Provision the archive

Scilo uses the same `RUSTIC_PASSWORD` and S3 credentials from
`secrets/scilo-rustic.env` for both repositories. Keep an offline copy of
the password. Koi also knows the primary password, so keep its S3 object
access scoped to `primary/`. The
[archive profile](../nixos/modules/rustic/archive.toml) uses
`sciyoshi-rustic-hot/archive/` and `sciyoshi-rustic-cold/archive/` together.

From the checkout root on sci, initialize **once**, only after confirming
both prefixes are empty and reviewing storage charges. Never initialize an
existing or inaccessible repository. Scheduled jobs cannot initialize it.

```sh
export archive="$PWD/nixos/modules/rustic/archive"
sops exec-env secrets/scilo-rustic.env \
  'rustic -P "$archive" --no-cache init'
```

After deployment, check the timers on scilo. Starting the media job manually
also runs the hot backup. The initial upload can take hours.

```sh
systemctl list-timers 'rustic-immich*'
sudo systemctl start --no-block rustic-immich-media.service
sudo journalctl -fu rustic-immich -u rustic-immich-media
```

### Verify an Immich restore

On sci, list both histories. The [hot/cold archive](https://rustic.cli.rs/docs/commands/init/cold_storage.html)
can list snapshots without retrieving the cold media. Keep both buckets.

```sh
export primary="$PWD/nixos/modules/rustic/primary" archive="$PWD/nixos/modules/rustic/archive"
sops exec-env secrets/scilo-rustic.env \
  'rustic -P "$primary" --no-cache snapshots --filter-host scilo --filter-label immich'
sops exec-env secrets/scilo-rustic.env \
  'rustic -P "$archive" --no-cache snapshots --filter-host scilo --filter-label immich-media'
```

Choose the matching hot and archive snapshot IDs, in that order. Request
retrieval of the required Paris packs in OVH and wait until available
before restoring the media. Retrieval can incur charges. Use separate
private destinations and keep production untouched.

```sh
read -r hot_id media_id
dest=$(mktemp -d)
export hot_id media_id dest
sops exec-env secrets/scilo-rustic.env \
  'rustic -P "$primary" --no-cache restore --no-ownership "$hot_id" "$dest/hot"'
sops exec-env secrets/scilo-rustic.env \
  'rustic -P "$archive" --no-cache restore --no-ownership "$media_id" "$dest/media"'
```

Use an isolated PostgreSQL 16 instance with the matching extensions,
including pgvector and VectorChord. Create an empty `immich` database owned
by the `immich` role. As its database administrator run
`pg_restore --exit-on-error --dbname=immich "$dest/hot/run/rustic-immich/immich.dump"`.
Combine the restored `profile/` and media directories from each copy of
`media/data/immich/`. Preserve the container path `/usr/src/app/upload`.
Follow [Immich's recovery guide](https://docs.immich.app/administration/backup-and-restore/)
for storage checks and regeneration. Verify a photo, a motion photo, a video
and album membership before relying on the archive.

## Archive retention

The [archive profile](../nixos/modules/rustic/archive.toml) keeps 30 daily,
12 weekly, 24 monthly and all yearly snapshots per host and label when
`forget` runs. Both `forget` and `prune` are manual. Before applying either
retention policy, check that the hot database snapshots needed to recover
the retained media are protected. The repositories select snapshots
independently.

Preview on sci with maintenance credentials. Always pass `--keep-pack 183d`
when pruning the archive. Rustic 0.12 takes this option on the command line.
It protects young packs from repacking and removal.

```sh
archive="$PWD/nixos/modules/rustic/archive"
rustic -P "$archive" --dry-run forget
rustic -P "$archive" --dry-run prune --keep-pack 183d
```

## Primary retention

The `[forget]` policy in [primary.toml](../nixos/modules/rustic/primary.toml) keeps 48 hourly, 30 daily, 12 weekly,
24 monthly and all yearly recovery points per host and label. Changing
the source paths within a job keeps the same history for retention.

Maintenance is manual on sci. The hourly jobs only back up. After a
verified restore, use the primary profile and maintenance credentials with
delete access. Preview the daily retention decision and weekly cleanup
separately.

```sh
profile="$PWD/nixos/modules/rustic/primary"
rustic -P "$profile" --dry-run forget
rustic -P "$profile" --dry-run prune
```

Review each preview before rerunning its command without `--dry-run`.
`forget` removes snapshot references. Preview `prune` again after applying
`forget` to see the new repository-wide space savings. Leave the default
pack deletion delay in place. Never apply bucket lifecycle expiry to
individual repository objects.

## Personal backups on sci

[The personal job](../hosts/sci/backups.nix) runs hourly at minute 20.
It includes Desktop, Documents, `/srv/data/Content/home` and every project
under `~/workspace/projects`. Adding or removing a project needs no
configuration change. A file named
`CACHEDIR.TAG` or `.nobackup` excludes its entire directory tree.
Rustic checks the filename alone. Git ignore rules do not apply.

Before deploying, review the sources and repository access. Koi can read
the shared primary repository, including personal snapshots. The project
filters skip some local environment files, but Git history and ignored
files can still contain secrets. Keep work projects outside these sources.

Keep sci's `OVH_USER_ID`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` and
the primary `RUSTIC_PASSWORD` in `secrets/sci-rustic.env`. Use `sops edit`
to rotate them. Only sci's native PQ age identity and the recovery identity
receive this file. Sops-nix installs it at `/run/secrets/rustic_primary_env`.
Keep maintenance credentials separate. Check that `/srv/data` is mounted
before testing the job.

On a rebuild, preserve `/persist/var/lib/sops-nix/key.txt`. If the identity
is lost, generate a replacement with `age-keygen -pq` at that path as root,
update `sci_pq` in `.sops.yaml` with the new public recipient, and run
`sops updatekeys secrets/sci-rustic.env` with the recovery identity
before activating. SSH key import is disabled.

Restore a `personal` snapshot filtered to host `sci` into a private
temporary directory. Verify a local branch and an untracked file.

## Service backups on sci

The [services job](../hosts/sci/backups.nix) runs daily at 04:40 Toronto
time and writes one snapshot to `primary`. Both sci timers catch up after
downtime. Services stay online, so files can change during the backup.
Anyone with read access to `primary` and its password, including koi, can
recover the integration credentials and pairing keys.

Restore one `sci` snapshot labeled `services` into a private temporary directory.
Keep the five directories under `persist/var/lib/` together with the two JSON
files under `persist/credentials/`. Check the Home Assistant and Zigbee SQLite
databases with `PRAGMA integrity_check;` on a disposable copy with any matching
WAL files. If a check fails, try an earlier snapshot. Keep the test isolated
from the live radios and network. For recovery, preserve ownership and modes
and restore the [Home Assistant credentials](home-assistant.md) before starting
the services.

## Future backups on sci

1. **Review the selection.** Consider an independent copy of personal files
   on Misaki. For the daily archive, select pictures, videos, original music
   projects, recordings and screenshots. Skip downloads, games and model weights.

2. **Keep recovery credentials separate.** Keep host SSH keys and
   bootstrap credentials in a separate offline recovery
   kit where identity continuity is needed. Re-enroll replacement nodes.
   Keep the backup passwords and S3 keys out of their own recovery path.

3. **Automate after restore tests.** Use systemd timers with catch-up after
   sleep, retries, and separate success tracking per destination. Install
   root-owned credentials outside Git and load them with systemd credentials.
   Keep backup and maintenance access separate. Review bucket versioning,
   overwrite protection and Object Lock before creating production buckets.
   Keep existing Borg coverage until replacement restores are verified.

4. **Bound history and test recovery.** Use the [primary policy](#primary-retention)
   for immediately recoverable data.
   Preview retention and pruning separately. Use `prune --keep-pack 183d`
   for Paris to allow for OVH's 4,380-hour minimum. Never expire individual
   repository objects by bucket age. Alert on errors, missing snapshots or
   low Misaki space. Verify primary restores monthly and retrieve a sample
   of cold files quarterly. Test a rebuild with an empty cache, including a
   recovery from Misaki while OVH is unavailable.
