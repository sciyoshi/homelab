# Koi operations

Koi is the OVH VPS at `149.56.135.22` and `2607:5300:205:200::b755`.
For routine updates see [deployment](deployment.md#test-a-local-change).
Use [monitoring](monitoring.md) to check the fleet.

## Access and recovery

Use `ssh sciyoshi@koi` over Tailscale. OpenSSH listens on `100.102.219.23`
and `fd7a:115c:a1e0::ad3a:db18` on port 22. Update both addresses in
[the host](../hosts/koi/default.nix) if Koi gets a new Tailscale identity. Public port 22
serves [Git via Knot](#tangled-knot). Root SSH and password logins
are disabled. Agent forwarding and passwordless sudo remain available.

[Disko](../hosts/koi/disko.nix) partitions the 40 GiB `/dev/sda` and
creates the read-only `blank` snapshot on `koi-btrfs` before installation.
[Boot recovery](../hosts/koi/rollback.nix) restores `root` from `blank` at
each boot. `/home`, `/nix` and `/persist` survive, including the persisted
SSH keys, machine ID, Tailscale identity, logs and root home directory.

Rollback refuses to delete root if the blank snapshot is invalid or the
persistent ED25519 host key is missing. Choose GRUB's `no-rollback`
specialisation (or append `impermanence.disable=1` to the kernel command line)
for recovery. New service state must be added to `environment.persistence`.

## SOPS identity

On first activation, sops-nix generates a native age identity at
`/persist/var/lib/sops-nix/key.txt`. It survives root rollback. To read only
the public recipient on Koi, run
`sudo grep '^# public key:' /persist/var/lib/sops-nix/key.txt`.
If the file is lost, a newly generated identity cannot decrypt secrets
encrypted to the old one. Keep a separate backed-up recipient on `sci`.

Only the native post-quantum age identities on Koi and `sci` can decrypt
`secrets/koi.yaml`. Koi disables SSH host key import for both age and GnuPG.
On `sci`, SOPS reads `~/.config/sops/age/keys.txt`. Run
`sops edit secrets/koi.yaml` from the repository root. Set
`cloudflare_dns_api_token` to the raw Cloudflare token for ACME, without a
`CF_DNS_API_TOKEN=` prefix.

To replace a lost Koi identity, update the Koi recipient in `.sops.yaml`.
Using the backed-up identity on `sci`, run `sops updatekeys secrets/koi.yaml`
and then `sops rotate -i secrets/koi.yaml`. Repeat for `secrets/koi-rustic.env`
if provisioned. Commit the updated encrypted files with the recipient change.

## Fresh installation

Review [the boot configuration](../hosts/koi/hardware.nix) and
[OVH networking](../hosts/koi/networking.nix) first. **The install command
repartitions the target disk.**

For a fresh installation, first inspect the target disk and network, authorize
the homelab SSH key, and complete any provider-mandated password change. Keep
the temporary password outside Git (`passwd` is ignored). Stage the SSH host
keys and machine ID in a private directory with this layout.

```text
<extra-files>/persist/etc/ssh/ssh_host_ed25519_key{,.pub}
<extra-files>/persist/etc/ssh/ssh_host_mldsa44_ed25519_key{,.pub}
<extra-files>/persist/etc/ssh/ssh_host_rsa_key{,.pub}
<extra-files>/persist/etc/machine-id
```

For a fresh install without a saved Tailscale identity, prepare a temporary
installer configuration with `services.openssh.openFirewall = true` and
`systemd.services.comin.enable = false`. Keep the key-only `sciyoshi` login. This
allows sshd to listen on all addresses and disables the Git port redirect.
After enrollment, check `tailscale ip` against both addresses in the host
configuration before restoring the normal settings. Keep these temporary
changes off the deployment branches.

Validate and build, then install with
[nixos-anywhere](https://github.com/nix-community/nixos-anywhere/blob/main/docs/quickstart.md).

```sh
nix flake check --no-build
nix build .#nixosConfigurations.koi.config.system.build.toplevel
# Destructive: repartitions /dev/sda on the target VPS.
nix run github:nix-community/nixos-anywhere -- \
  --flake .#koi --target-host debian@149.56.135.22 \
  --extra-files <extra-files>
```

Keep the homelab key available through `ssh-agent`. Nixos-anywhere generates
its own temporary installation key. Passing an encrypted private key with
`-i` instead requires its passphrase separately.

If bootstrapping over public SSH, log in as `sciyoshi` and run
`sudo tailscale up`. Follow the login URL. Tailscale state persists under
`/persist`. From another tailnet machine, verify a new SSH session and
`sudo -n id -u` before switching to the normal configuration. Keep that
session open and verify a second connection after the switch.

Check `systemctl --failed` and mounts for `/`, `/home`, `/nix`, and `/persist`.
Reboot with disposable marker files in root and persistent storage to check
that root resets and persistent state survives. Verify the host key fingerprints
and Tailscale access again after reboot.

On 2026-11-17 the root marker disappeared and the markers under `/persist`,
`/home`, `/nix` and `/root` survived. Also verify machine ID, IPv4 and IPv6
connectivity and passwordless sudo after reinstalling.

## PDS HTTPS

Review [the HTTPS module](../nixos/services/pds-https.nix) and
[shared Caddy configuration](../nixos/services/caddy.nix) before changing DNS.

In Cloudflare, keep `koi.sciyoshi.com` pointed at the VPS with A and AAAA
records. Both `pds` and `*.pds` are DNS-only CNAMEs to `koi.sciyoshi.com`.
NixOS ACME uses Cloudflare DNS-01 to issue one Let's Encrypt certificate for
both PDS names. It writes TXT records directly at `_acme-challenge.pds`
because the wildcard would otherwise point the challenge at `koi`.
If the token is IP-restricted, allow both public addresses listed above.

After deployment, check issuance and the renewal timer on Koi.

```sh
sudo journalctl -b -u acme-order-renew-pds.sciyoshi.com.service -u caddy.service
systemctl list-timers 'acme*'
```

From a workstation, check both names and confirm `inviteCodeRequired` is true.

```sh
curl -fsS https://pds.sciyoshi.com/xrpc/_health
curl -fsS https://test.pds.sciyoshi.com/xrpc/_health
curl -fsS https://pds.sciyoshi.com/xrpc/com.atproto.server.describeServer
```

## Tranquil PDS

[Tranquil](../nixos/services/tranquil-pds.nix) stores PostgreSQL data and
blobs locally. [Provision and verify backups](backups.md#enable-backups-on-koi)
and preserve the keys needed to decrypt `secrets/koi.yaml` before relying
on the account.

The SOPS field `tranquil_env` contains a multiline systemd environment file
with independent `MASTER_KEY`, `JWT_SECRET` and `DPOP_SECRET` values. Preserve
the original master key when restoring the database. Changing the environment
file restarts Tranquil.

Tranquil sends account mail from `noreply@mail.sciyoshi.com` through
[Resend SMTP](https://resend.com/docs/send-with-smtp) on port 465 with
implicit TLS. Keep `mail.sciyoshi.com` verified in Resend. Store the raw
sending-only API key in `resend_api_key` in `secrets/koi.yaml`. SOPS renders
the SMTP credentials in `/run/secrets/rendered/tranquil_smtp_env` and
restarts Tranquil when they change. Rotate this key independently of
`tranquil_env`.

The first account becomes administrator. For an existing account, follow
the [migration guide](https://atproto.com/guides/account-migration) to retain
the DID. For each new `did:plc` account, Tranquil puts Koi's configured
public recovery key first in `rotationKeys`, followed by the account signing
key. Keep the recovery private key offline. Changing the setting does not
update existing accounts.

1. On Koi, retrieve the current bootstrap invite privately. It changes on
   startup while there are no accounts.

   ```sh
   sudo journalctl -b -u tranquil-pds.service -g 'Bootstrap invite code' -n 1 -o cat
   ```

2. [Register](https://pds.sciyoshi.com/app/register) with the invite, a
   temporary handle such as `samuel.pds.sciyoshi.com`, and `did:plc`.
   Tranquil creates the DID during signup. Check that the first rotation key
   matches `secrets.plc_rotation_key` in `hosts/koi/default.nix`. Replace the
   example DID below with the account DID.

   ```sh
   curl -fsS 'https://plc.directory/did:plc:YOUR_DID_SUFFIX/data' | jq '.rotationKeys'
   ```

3. Enter the emailed code on the verification page. If delivery fails, check
   the Resend email log and the Tranquil service journal on Koi before
   requesting a fresh code.

4. In [Settings](https://pds.sciyoshi.com/app/settings), choose **Change
   Handle → Custom Domain** and enter `sciyoshi.com`. Add the displayed TXT
   value (`did=did:plc:…`) at `_atproto` in the `sciyoshi.com` zone, then
   verify the handle. The server's `did:web:pds.sciyoshi.com` is separate
   from the account DID.

## Tangled Knot

Keep `git.sciyoshi.com` as a DNS-only CNAME to `koi.sciyoshi.com`. The
name is the [Knot's identity](../nixos/services/tangled-knot.nix). Public SSH
uses port 22. Remove any `Port 2222` override for `git.sciyoshi.com` and
use Tangled's SSH clone URLs as shown.

The `sciyoshi.com` DID administers the Knot. Membership controls repository
creation. Knot publishes the ACME contact address as its operator email.
New repositories use SHA-256, which precludes direct GitHub mirroring.
See [Tangled's setup guide](https://tangled.org/docs/self-hosting/knot/).

Keep `knot_master_key` in `secrets/koi.yaml` and back up the SOPS recovery
identity off-host. SOPS renders `KNOT_MASTER_KEY` at runtime. Never generate
a replacement for an existing Knot. The original key unlocks the sealed
signing keys in `/var/lib/knot`.

After deployment, check the service and relay discovery on Koi.

```sh
systemctl status knot-rs caddy
curl -fsS https://git.sciyoshi.com/xrpc/_health
knot-server --config /etc/knot/config.toml doctor
sudo systemctl start rustic-tangled-knot.service
systemctl list-timers rustic-tangled-knot.timer
```

Sign in as `sciyoshi.com`, add `git.sciyoshi.com` in
[Settings → Knots](https://tangled.org/settings/knots), then try a push
to a new repository using its SSH URL.

The hourly `tangled-knot` Rustic job backs up the live `/var/lib/knot`
directory, including repositories, LFS objects, sealed keys and the SSH
host key. Writes can race the backup. For recovery, stop `knot-rs`, restore
the whole directory into the persistent mount with owner `knot:knot`, and
check that the original master key is available before restarting.
