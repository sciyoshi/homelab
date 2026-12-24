# Monitoring

Koi runs the [monitoring stack](../nixos/services/monitoring/) for `koi`,
`sci` and `scilo`. If Koi or its email path is down, alerts cannot reach you.

## Dashboards and alerts

Open [Grafana](https://grafana.sciyoshi.com) from the tailnet. Sign in as
`admin` with the initial password from the following command. Grafana generates
the password and its encryption key on first start. Both persist across reboots.

```sh
ssh sciyoshi@koi sudo cat /var/lib/grafana/admin-password
```

In [Deployments and backups](https://grafana.sciyoshi.com/d/deployments-backups),
each timeline row shows the revisions Comin successfully activated on one
host. Hover over a short segment to see its SHA or click it for the GitHub
commit link. A local test commit may only exist on the host.

The table shows the last successful backup per host and job in your browser's
time zone. It retains the last known time while a host is offline. “No success
recorded” means Prometheus has no retained success timestamp for that job.

In [Host Overview](https://grafana.sciyoshi.com/d/host-overview), select a
host to inspect CPU, load, memory, swap, pressure, filesystems and network traffic.
Prometheus samples every 30 seconds and retains up to 30 days with a 1 GB
target. Alertmanager emails failures and recoveries to the ACME contact through
[Resend SMTP](https://resend.com/docs/send-with-smtp) using `resend_api_key`.
Unresolved alerts repeat every 12 hours.

- Comin alerts cover failed evaluations, builds and activations on koi, sci and
  scilo, and GitHub fetch failures lasting 15 minutes. Check `comin status`
  and `journalctl -u comin` on the affected host. The timeline uses scrape
  times and can miss short-lived changes between scrapes.
- Failed database copies and Rustic uploads raise alerts. Missing or stale
  success timestamps alert after 90 minutes for hourly jobs and 36 hours
  for daily jobs. Verify OVH data with the
  [PDS](backups.md#verify-a-pds-restore-on-sci), [Vaultwarden](backups.md#verify-a-vaultwarden-restore-on-sci)
  and [Immich](backups.md#verify-an-immich-restore) restore checks.
- Less than 10% available disk space for 15 minutes alerts on writable
  filesystems. The exporter tracks `/`, `/boot` and mounts directly under
  `/media`, plus sci's separate `/srv/data` disk. The Btrfs root shares
  space with `/home`, `/persist` and `/nix`.
- Memory pressure alerts when at least one task stalls on memory for over
  10% of the time, measured over five minutes and sustained for ten minutes.
- Five minutes without either exporter triggers a host alert. A single
  failed scrape target or a failed backup collector alerts separately.

Koi still checks `sci` while it sleeps. A planned shutdown can trigger
the same host alert as an outage. See the [alert rules](../nixos/services/monitoring/rules.yml.in)
for exact conditions.

## Verify access

Caddy binds Grafana to `100.102.219.23:443` and the PDS and Knot to the public
addresses. Koi's Prometheus, Alertmanager, exporters and Grafana backend
listen on loopback. Prometheus also scrapes sci and scilo over Tailscale on TCP
4243 (Comin) and 9100 (Node Exporter).

In Cloudflare, maintain the DNS-only A record for
`grafana.sciyoshi.com` manually. It should point to `100.102.219.23`.
The name and IP are public. Access requires the tailnet. NixOS ACME
manages the temporary DNS-01 TXT records for certificate renewal.

After deployment, verify DNS and HTTPS from a tailnet client, then check
the targets and alerts on Koi.

```sh
getent ahostsv4 grafana.sciyoshi.com
curl -fsS https://grafana.sciyoshi.com/api/health
curl -fsS http://scilo:4243/metrics | grep '^comin_deployment_info'
curl -fsS http://scilo:9100/metrics | grep '^node_load1 '
ssh sciyoshi@koi 'curl -fsS http://127.0.0.1:9090/api/v1/targets' | jq '.data.activeTargets[] | [.scrapeUrl,.health,.lastError]'
ssh sciyoshi@koi 'curl -fsS http://127.0.0.1:9090/api/v1/alerts' | jq '.data.alerts'
ssh sciyoshi@koi 'sudo journalctl -b -u acme-order-renew-grafana.sciyoshi.com -u caddy -u alertmanager -n 60'
```

## Add a host or change backup jobs

To add a NixOS host running Comin, import
[exporters.nix](../nixos/services/monitoring/exporters.nix), set
`homelab.monitoring.exporterIP` to its Tailscale IPv4 address and add its
MagicDNS name to `homelab.monitoring.peers` on Koi.

Declare each backup once under `homelab.rustic.backups.<label>` in the
host or its service module. Set `minute` for an hourly run (default 0).
Set `hour` as well for a daily run. List prerequisite services whose
failures should alert in `extraUnits`, without the `.service` suffix.
See [Tranquil](../nixos/services/tranquil-pds.nix) for a database dump and
[Immich](../nixos/immich.nix) for both schedules.

Each host exports its own service states and success timestamps. Koi
[generates the monitoring rules](../nixos/services/monitoring/backup-targets.nix)
and Grafana queries from the jobs configured on itself and its peers.
Each host and label gets a missing-timestamp check even before its first
successful run. Removing the job from Nix also removes that expectation.
Deploy Koi as well as the backup host when changing the monitored jobs.

On x86_64 Linux, `nix flake check --no-build` checks that backup hosts are
scraped, their collectors are enabled and the extra services exist.

To run the rendered alert tests alone on x86_64 Linux without sending email, use
`nix build --no-link -L .#checks.x86_64-linux.monitoring-rules`.

## Move the stack

When moving the stack, keep [backup.nix](../nixos/services/monitoring/backup.nix)
and the exporters on the backup host. Move the monitoring import, Grafana domain, sender and
scrape configuration to the new host. Set its `homelab.monitoring.tailnetIP`,
provide the Cloudflare and Resend secrets, and arrange private connectivity
to the exporters before changing the loopback targets. Keep the monitored
host's name on each target. Update the Cloudflare A record to the new Tailscale IP.
