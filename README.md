# homelab

Personal Nix configuration for my machines and homelab. This repo is normally
checked out at `~/.homelab`; on newer machines I may use `~/.setup`.

The goal is centralized editing and automation with local escape hatches:

- most work happens from `fellow-sci` or `sci`
- hosts keep a local checkout so I can run quick local switches for testing
- remote hosts should eventually deploy automatically every day
- rollbacks should stay easy, either through Nix generations or deploy tooling

## Hosts

| Host | Platform | Role |
| --- | --- | --- |
| `fellow-sci` | `aarch64-darwin` | Mac laptop, main automation/editing host, nix-darwin + Home Manager + Homebrew |
| `sci` | `x86_64-linux` | Home Linux desktop, niri/hyprland, Nvidia GPU, local ML workloads |
| `scilo` | `x86_64-linux` | Home Linux server, persistent services, backups, home automation, media |
| `misaki` | `aarch64-linux` | Raspberry Pi in Montreal, borg backup target |
| `koi` | `x86_64-linux` | OVH VPS, Btrfs root rollback, Tailscale |

There is also a standalone Home Manager output:

| Output | Platform | Role |
| --- | --- | --- |
| `homeConfigurations.sciyoshi` | `x86_64-linux` | Ubuntu/WSL2 VM profile |

## Repository Layout

```text
flake.nix                  # inputs and output dispatcher
nix/
  checks.nix               # isolated profiles and monitoring tests
  darwin.nix               # darwinConfigurations
  nixos.nix                # nixosConfigurations
  home-manager.nix         # NixOS, Darwin and standalone Ubuntu/WSL2 integration
  shell.nix                # devShell
  sd-utils/                # custom sd-image module for misaki
hosts/
  fellow-sci/default.nix   # Mac: profile, optional modules and machine facts
  sci/                     # default.nix, hardware.nix, devices.nix, edid.bin, rollback.nix
  scilo/                   # default.nix, hardware.nix
  koi/                     # default.nix, hardware.nix, disko.nix, networking.nix, rollback.nix
  misaki.nix               # Raspberry Pi backup target
nixos/                     # shared NixOS modules and service configs
  profiles/                # base, desktop and server profiles
  desktop/                 # applications, audio, fonts, networking and session
  modules/                 # administration, OpenSSH, development DNS, gaming and Nvidia
  modules/rustic/          # scheduled jobs, BHS primary and BHS/Paris archive
  services/monitoring/     # Prometheus, Alertmanager, Grafana and backup metrics
  services/home-assistant/ # native HA on sci, separate from scilo's container
  services/pds-https.nix   # Caddy and DNS-01 certificates for the PDS
  services/tangled-knot.nix # Git hosting on Koi, Caddy and hourly backups
  services/tranquil-pds.nix # Tranquil, PostgreSQL and persistent PDS data
  services/vaultwarden.nix # Vaultwarden on scilo and hourly Rustic backups
darwin/                    # shared nix-darwin modules
  profiles/workstation.nix # defaults for any personal Mac
  modules/                 # Determinate, defaults, Homebrew, applications, fonts
                           # and login environment; optional development and Comin
home/                      # Home Manager modules
  darwin/                  # macOS user preferences
  linux/                   # desktop preferences, agents, gaming and local inference
  standalone.nix           # Ubuntu/WSL2 user and generic Linux settings
overlays/                  # custom package overlays
k3s/                       # Kubernetes-side config artifacts
secrets.yaml               # shared SOPS secrets
secrets/koi.yaml           # Koi-only SOPS secrets
secrets/koi-rustic.env     # SOPS-encrypted Rustic credentials for koi
secrets/scilo-rustic.env   # SOPS-encrypted Rustic credentials for scilo
.sops.yaml                 # sops recipients
```

## Linux desktops

For a new desktop, register the host in `nix/nixos.nix`, import its hardware
and `nixos/profiles/desktop.nix`, and set the hostname, state version, bootloader
and login credentials. The desktop profile includes the base profile and
Niri and Hyprland sessions. Home Manager configures Waybar, Wofi and the
Firefox profile. NixOS installs Firefox.

See `hosts/sci/default.nix` for optional imports. Its display and radio settings
live in `hosts/sci/devices.nix`. Keep local inference, gaming, Nvidia, development
DNS and native Home Assistant specific to machines that need them.

## Linux servers

`scilo` and `koi` import [the server profile](nixos/profiles/server.nix).
It includes the base account and Nix settings, administration tools, shell
defaults and OpenSSH. For a new server, register it in `nix/nixos.nix`, import
its hardware and the server profile, and set the hostname, state version,
bootloader and storage. Select workloads in the host.

Configure SSH keys, authentication and firewall rules explicitly. The profile
enables OpenSSH and leaves its firewall setting at the NixOS default. On
`koi`, the host sets `services.openssh.openFirewall = false` and trusts
`tailscale0`. Keep Tailscale enrollment, sudo policy, garbage collection and
upgrades in the host. `misaki` still uses `nixos/configuration.nix`.

## Local GGUF models on sci

Run `glimmer` for an offline chat with Muse Glimmer 1.5 30B on the RTX 4080.
It starts with an 8K context and low reasoning effort. Use `/exit` to release
the GPU, or `nvtop` in another terminal to watch memory use.

To describe a screenshot in one turn, run

```sh
glimmer --image /path/to/screenshot.png -p "Describe this screenshot." --single-turn
```

Both the CLI and server run the Glimmer 1.5 Q8 vision projector on the CPU.
llama.cpp fits the language model to available VRAM with a 1 GiB target
margin and runs any remaining layers on the CPU. If the projector is missing,
`glimmer` warns and starts in text-only mode. To restore vision, download
the projector alongside the model on the mounted data drive.

```sh
repo=unsloth/Muse-Glimmer-1.5-30B-GGUF
mountpoint -q /srv/data && hf download "$repo" mmproj-Muse-Glimmer-1.5-30B-Q8_0.gguf \
  --local-dir "${GGUF_MODELS_DIR:?}/$repo" \
  --revision 3fd47b689ebdc2e160b537717cae869a85e1811a
```

For Pi, close the standalone chat first. Start `glimmer serve` in one terminal,
then run `pi --model local/glimmer` in the project directory in another.
To attach an image, run `pi --model local/glimmer -p @/path/to/screenshot.png "Describe this screenshot."`.
The server listens on `127.0.0.1:9931` and uses a 32K context with an 8-bit
KV cache. Stop it with Ctrl+C when finished to free VRAM. Nothing starts
at login. Home Manager declares the local provider in
`~/.config/pi/agent/models.json` on `sci`.

Keep GGUFs in `/srv/data/dev/ai/models/<publisher>/<repo>/<original filename>`.
The publisher and repo match the Hugging Face download, so different
quantizations of one release sit together. The separate Btrfs data drive survives
root rollback. Home Manager sets `GGUF_MODELS_DIR` and installs CUDA llama.cpp,
`hf` and `nvtop` on `sci`. Model downloads are independent of rebuilds.

To benchmark Glimmer, run the following with the chat closed. If the model
is missing, this first downloads the tested revision.

```sh
repo=unsloth/Muse-Glimmer-1.5-30B-GGUF
file=Muse-Glimmer-1.5-30B-UD-Q4_K_XL.gguf
dir="${GGUF_MODELS_DIR:?}/$repo"
if mountpoint -q /srv/data && [ ! -e "$dir/$file" ]; then
  hf download "$repo" "$file" --local-dir "$dir" \
    --revision ed6648bec6218743a833b54606b4ab8a6fce0d87
fi
llama-bench -m "$dir/$file" -ngl 99 -fa on -p 512 -n 128 -d 0,4096 -r 3
```

## Zigbee on sci

The ConBee II USB adapter uses Home Assistant's built-in **Zigbee Home
Automation (ZHA)** integration. Its dependencies and serial-device permissions
are enabled through `services.home-assistant.extraComponents` in
`nixos/services/home-assistant/default.nix`.

After activating the NixOS configuration, open Settings → Devices & services
in Home Assistant and configure the discovered ConBee II, or add **Zigbee Home
Automation** manually. Select this stable serial path:

```text
/dev/serial/by-id/usb-dresden_elektronik_ingenieurtechnik_GmbH_ConBee_II_DE2234146-if00
```

If radio detection fails, select **deCONZ** as the radio type. Complete the
setup, then add devices through ZHA while putting each device into pairing
mode. Zigbee state is stored in Home Assistant's existing persisted directory.
Only one service can use the adapter at a time.

Upstream instructions: [Zigbee Home Automation](https://www.home-assistant.io/integrations/zha/).

### Desk Knob

The managed automation in `nixos/services/home-assistant/automations.nix` uses a
single press of Desk Knob (`8c:65:a3:ff:fe:ba:75:5b`) to control Floor Lamp
(`light.office_floor_lamp`), Asano Lamp
(`light.kajplats_e12_cws_globe_800lm`), and Casper Glow (`light.jar_0_fe6e`).
If any reports on, it turns all three off; otherwise it turns all three on.
Unavailable lights cannot be controlled and do not count as on.

Before enabling this automation, remove Floor Lamp from the ZHA **Office
Lights** group (group 2), and remove any direct on/off binding from Desk Knob
to the outlet. Direct control would change the outlet before HA evaluates the
three lights. Keep both devices paired to ZHA.

In Developer tools → Events, listen for `zha_event` and press the knob once.
The automation accepts `toggle` (command mode) or `remote_button_short_press`
(event mode), from endpoint 1, cluster 6. HA must receive this event; group
membership alone does not establish that. Confirm event delivery and the
absence of direct outlet control before switching the NixOS configuration.
Then test a press with all three off, and again with only one on. This path
requires Home Assistant to be running. Rotation and long presses are not
handled by this automation.

## Thread and Matter on sci

The ZG-808Z USB stick (CC2652P1 + CH340C) is dedicated to Thread. It was flashed
with `CC1352P2_CC2652P_launchpad_ot_rcp_2025_3_1.hex` from
[Koenkk's OpenThread RCP release 2025.3.1](https://github.com/Koenkk/OpenThread-TexasInstruments-firmware/releases/tag/2025.3.1).
The write passed CRC verification. The stock dump in
`~/zigbee-firmware-backup/zg808z-stock.bin` did **not** pass subsequent CRC
verification; it is not a verified recovery image. Keep firmware backups out
of this repository.

NixOS runs `otbr-agent` with this radio at **460800 baud**, without hardware
flow control, using wired LAN interface `enp5s0`. The radio URL must include
`uart-init-deassert`; without it, this adapter fails Spinel initialization.
With it, the radio version probe reports `OPENTHREAD/1.4.0-Koenkk-2025.3.1`.
The serial device is:

```text
/dev/serial/by-id/usb-1a86_USB_Serial-if00-port0
```

This CH340 adapter has no unique USB serial number. Revisit the device path if
another identical adapter is added. Do not configure this stick in ZHA; the
ConBee II continues to handle Zigbee.

After reviewing and switching the NixOS configuration:

1. Check `systemctl status otbr-agent matter-server` and
   `journalctl -u otbr-agent -u matter-server -b`.
2. In Home Assistant, add **OpenThread Border Router** under Settings → Devices
   & services with URL `http://127.0.0.1:5583`. On first setup, HA creates a new
   Thread network if no preferred dataset exists; network keys belong in service
   state, not Nix configuration.
3. Add **Matter**, choose an existing/custom Matter server rather than an
   automatically installed app, and enter `ws://127.0.0.1:5580/ws`.
4. In the Thread settings, make the new network preferred. Check that
   `sudo ot-ctl state` reports `leader` or `router` before pairing.
5. For pairing directly from `sci`, open `http://127.0.0.1:5580` in its browser.
   Matter Server's dashboard has **Commission node → Commission new Thread
   device**. Local Bluetooth commissioning is enabled on adapter `hci0`.
6. Obtain the active Thread dataset with `sudo ot-ctl dataset active -x`.
   Copy only the hexadecimal line into **Thread dataset**, then select **Set
   Thread Dataset**. This value contains network keys; keep it out of the repo.
7. Put the KAJPLATS bulb in pairing mode near the desktop, enter its printed
   Matter setup code in **Pairing code**, and select **Commission**. After
   commissioning, the bulb should appear in HA's Matter integration. This
   desktop pairing path has been verified with the Asano Lamp KAJPLATS bulb.

Phone pairing is also available through the Companion app. First send the
preferred Thread network credentials to the phone: Android uses Settings →
Companion app → Troubleshooting → Sync Thread credentials; iPhone uses the
Thread settings → Send credentials to phone. Then use **Add Matter device**
and scan the bulb's QR code while connected to the home LAN.

The host-scoped `overlays/matter-server.nix` skips malformed PAA certificates
during the startup download. The current DCL contains an NXP certificate that
Cryptography rejects; without this patch the server remains running but never
opens port 5580. IKEA's root parses successfully. The patch leaves device
attestation enabled and does not add the rejected certificate to the trust store.

OTBR and Matter Server expose their control APIs only on localhost. The wired
LAN permits UDP 5353 (mDNS) and 5540 (Matter); `wpan0` also permits UDP 53 for
Thread DNS. Working local IPv6 and multicast are required; an IPv6 internet
connection is not. `sci` must remain awake for its border router to operate.

`/var/lib/thread`, `/var/lib/matter-server`, and Home Assistant's configuration
are persisted under `/persist`. These contain the Thread network and Matter
pairing credentials; losing them may require pairing devices again. Matter
Server uses a dedicated static service user so its state has stable ownership
across root resets.

References: [OpenThread Border Router integration](https://www.home-assistant.io/integrations/otbr/),
[Thread setup](https://www.home-assistant.io/integrations/thread/),
[Matter pairing](https://www.home-assistant.io/integrations/matter/).

## Eufy Security on sci

Home Assistant's Eufy Security integration and the `eufy-security-ws` bridge
follow their upstream default branches through `flake.lock`. Run
`nix flake update eufy-security eufy-security-ws` to update just these inputs.
The overlay builds both packages from their upstream manifests and the bridge's
`package-lock.json`. HACS is unnecessary.

The native bridge listens on `127.0.0.1:3000`, with go2rtc on
`127.0.0.1:1984` (API) and
`127.0.0.1:8554` (RTSP). Home Assistant handles access from browsers.

Create a separate Eufy account, share the home/devices with it with admin access,
and log into that account in the Eufy app once to accept the invitation. Provision
its credentials locally, outside Git and the Nix store:

```sh
sudo install -d -m 0700 /persist/credentials
sudo test -e /persist/credentials/eufy-security.json || \
  sudo install -m 0600 /dev/null /persist/credentials/eufy-security.json
sudoedit /persist/credentials/eufy-security.json
```

Use this JSON structure, replacing the placeholders and setting `country` to
the account's two-letter country code (`CA` for Canada):

```json
{
  "username": "EUFY_ACCOUNT_EMAIL",
  "password": "EUFY_ACCOUNT_PASSWORD",
  "country": "CA"
}
```

The service remains stopped until this file exists. After activating the NixOS
configuration and saving the credentials, run `sudo systemctl restart eufy-security`.
Systemd supplies a private credential copy; bridge tokens and station state
persist under `/persist/var/lib/eufy-security`. Credential changes require a restart.

In Home Assistant, add **Eufy Security** under Settings → Devices & services,
using host `127.0.0.1` and port `3000`. Set its GO2RTC host option to `127.0.0.1`.
Complete any CAPTCHA or two-factor challenge through the integration's
reauthentication prompt. Enable device push notifications in Eufy's app for
events. The E340 doorbell and eufyCam 3C cameras are discovered from the shared
account; live video may need the camera's Start P2P Stream action and consumes
battery while active.

Start live video with `camera.turn_on` and stop it with `camera.turn_off` on
the relevant camera entity. Leave the integration's "No stream in HA" option
disabled. P2P video is converted on demand to H.264, capped at 1080 pixels high,
by go2rtc/FFmpeg for browser compatibility; Eufy's Auto mode can otherwise
deliver 4K H.265. This uses CPU on `sci` while viewing and does not change
camera recording settings.
The scale filter keeps an even width for the E340's portrait video and avoids
upscaling lower-resolution streams. An odd width makes the H.264 encoder fail
with `width not divisible by 2`.
The `eufy` FFmpeg input preset in `nixos/services/home-assistant/eufy.nix`
bounds startup probing to reduce the delay before video appears.
The integration inspects video headers rather than Eufy's sometimes stale
codec metadata. If a camera switches between H.265 and H.264, it reconnects
the go2rtc input so the transcoder sees the correct format. It also waits for
a complete codec header when joining an existing stream.
Front Door live-stream quality is set to Low in Eufy; Auto repeatedly stalled
in testing. If it sends a brief 4K burst and then the bridge reports no data,
reapply Low even if the integration already displays that value, then start a
fresh stream. The compatibility patch is `overlays/eufy-security-h264.patch`.

Useful diagnostics: `journalctl -u eufy-security -u go2rtc -u home-assistant`.
Upstream setup notes: [Eufy Security integration](https://github.com/fuatakgun/eufy_security)
and [bridge](https://github.com/bropat/eufy-security-ws).

## Home Assistant Funnel on sci

The `ha-tailscale` NixOS container provides a dedicated personal-tailnet node
named `ha-sci`. The desktop's normal Tailscale client can switch accounts
independently. The container uses userspace networking, an automatically chosen
UDP port, and the host's network namespace so Funnel can reach HA at
`http://127.0.0.1:8123`. It does not install a VPN interface, routes, or DNS
settings. The host's Internet connection, DNS, and any selected exit node still
affect its outbound connectivity.

The container's root is ephemeral, but its `/var/lib/tailscale` is bound to
the host's root-only `/var/lib/ha-tailscale`, persisted under
`/persist/var/lib/ha-tailscale`. This contains the node identity and must survive
reboots. No Tailscale auth key is needed: authenticate once in a browser and
Tailscale reuses its saved identity. `sci` has no `/run/secrets`; it includes the
sops-nix module but does not declare SOPS secrets.

Initial setup, after reviewing and switching the NixOS configuration:

1. In HA **Settings → System → Network → HTTP server**, enable **Trust
   X-Forwarded-For** and add **127.0.0.1** to **Trusted proxies**. Save and confirm
   the settings after HA restarts, within the five-minute confirmation window.
   HA 2026.8+ stores these settings in the UI; adding an `http:` YAML block is
   no longer the supported way to manage them.
2. Authenticate the dedicated node using your **personal** Tailscale account:

   ```sh
   sudo nixos-container run ha-tailscale -- tailscale up \
     --hostname=ha-sci --accept-dns=false --accept-routes=false
   ```

   Open the printed login URL, choose the personal tailnet, and approve the
   device if required. For unattended operation, disable key expiry for
   **ha-sci** in Tailscale's Machines page; otherwise reauthentication will be
   needed when the node key expires.
3. The `ha-funnel` service retries until the node is connected. View its output:

   ```sh
   sudo nixos-container run ha-tailscale -- journalctl -u ha-funnel -n 30
   ```

   If it prints a Funnel enablement URL, open it and approve HTTPS/Funnel for
   the personal tailnet. That tailnet needs MagicDNS, HTTPS certificates, and
   the `funnel` node attribute. The service retries automatically; it can also
   be restarted with:

   ```sh
   sudo nixos-container run ha-tailscale -- systemctl restart ha-funnel
   sudo nixos-container run ha-tailscale -- tailscale funnel status
   ```

4. Use the actual HTTPS URL printed by Funnel, normally
   `https://ha-sci.<personal-tailnet>.ts.net`, for Google Home's authorization,
   token, and fulfillment URLs. Test the HA login page from a phone on cellular
   with Tailscale disabled, then verify it still works after switching the
   desktop client to work. Funnel exposes the HA web service publicly; normal
   HA authentication still applies.

Funnel runs in the foreground under systemd, so stopping `ha-funnel` removes
the endpoint. It restarts on container boot. To stop public access temporarily:

```sh
sudo nixos-container run ha-tailscale -- systemctl stop ha-funnel
```

To disable it persistently, remove the container's `ha-funnel` service from
`nixos/services/home-assistant/funnel.nix` and switch. Do not run
`tailscale logout` or delete its state unless deliberately replacing this
node's identity.

References: [Tailscale Funnel](https://tailscale.com/docs/features/tailscale-funnel),
[Funnel CLI](https://tailscale.com/docs/reference/tailscale-cli/funnel), and
[HA HTTP settings](https://www.home-assistant.io/integrations/http/).

## Google Home on sci

The manual Google Home integration uses project `saint-hubert-0dba4` and the
public endpoint `https://ha-sci.platypus-locrian.ts.net`. It exposes all entities
supported by HA's Google Assistant integration and reports their state to
Google. Each additional HA installation should use its own project.

In Google Cloud, select that same project, enable the **HomeGraph API**, and
create a service account under **IAM & Admin → Service Accounts**. Following
the HA setup guide, give it **Service Account Token Creator**, then create a
JSON key under **Keys → Add key → Create new key**.

Install the downloaded file **before switching this configuration**:

```sh
sudo install -d -m 0700 /persist/credentials
sudo install -o root -g root -m 0600 "$HOME/Downloads/YOUR_DOWNLOADED_KEY.json" \
  /persist/credentials/google-home.json
```

The HA service requires that file at startup. Systemd supplies it privately as
`/run/credentials/home-assistant.service/google-home.json`; neither the key nor
its contents belong in Git or a Nix expression. This uses systemd credentials,
not SOPS or `/run/secrets`.

After switching, check `journalctl -u home-assistant` for setup errors. In the
Google Home app, use **Add → Works with Google Home**, select the integration
listed as `[test] <integration name>`, and log in to HA. Assign the imported
devices to the appropriate Google Home and rooms, then try “Hey Google, close
the Living Room curtains.” On Android Gemini, enable Google Home in its
Connected Apps settings if it is not already enabled.

After changing exposure settings and switching, say “Hey Google, sync my
devices” or run `google_assistant.request_sync` in HA's Developer Tools →
Actions to refresh the devices available in Google Home.

`overlays/home-assistant-google.nix` works around HA returning the previous
state in a successful Google command response when `report_state` is enabled
([upstream issue](https://github.com/home-assistant/core/issues/125793)). It
waits for device service handlers, including lights and covers, while keeping
background state reports enabled. This does not wait for a blind to finish
moving; its later position updates still go through Report State. HA's existing
two-second command deadline remains, so slow handlers can still return stale
state. Recheck this workaround when upgrading HA.

Reference: [Home Assistant's manual Google Assistant setup](https://www.home-assistant.io/integrations/google_assistant/#manual-setup-if-you-dont-have-home-assistant-cloud).

## Btrfs impermanence on sci

The Btrfs migration is complete. `sci` uses the filesystem labelled `sci-btrfs`
with separate `root`, `home`, `nix`, and `persist` subvolumes. On normal boots,
the initrd resets `root` from the read-only `blank` snapshot before mounting it.
`/home`, `/nix`, and `/persist` survive resets; system state that must persist
is listed in `hosts/sci/rollback.nix` and the service modules under
`nixos/services/home-assistant/`.

The login password hash lives in `/persist/passwords/sciyoshi`, outside Git and
the Nix store. Update this protected file when changing the password; `passwd`
changes alone will not survive a reset. Root reset refuses to proceed if the
file is missing or empty.

For troubleshooting, select the `no-rollback` boot specialisation. It adds
`impermanence.disable=1` to skip the root reset while keeping the same Btrfs
mounts. A failed reset blocks the normal root mount; use this entry or recovery
media to investigate.

## Rustic backups

The [NixOS module](nixos/modules/rustic/default.nix) maps each
`homelab.rustic.repositories` entry to a TOML profile and a runtime
environment file. Each `homelab.rustic.backups` entry defines a scheduled
job. Its name becomes the snapshot label. All paths in one job go into a
single snapshot with their original absolute paths.

The shared [primary profile](nixos/modules/rustic/primary.toml) uses BHS
Standard at `sciyoshi-rustic-hot/primary/`. Clients deduplicate across the
repository. Give each host its own OVH credentials. Every host with read
access and the repository password can decrypt every snapshot. Keep the
password and a working SOPS recovery identity offline.

### Enable backups on koi

1. The primary repository is initialized. Reuse its existing password.
   A 403 when listing snapshots can mean that the caller can list the
   bucket but cannot read another user's objects. Check access before
   attempting any writes.
2. In [OVH Object Storage Policy Users](https://github.com/ovh/docs/blob/develop/pages/storage_and_backup/object_storage/s3_identity_and_access_management/guide.en-ie.md),
   download any existing policy for `rustic-koi` and review it before importing
   the [writer policy](nixos/modules/rustic/primary-writer.json). It grants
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

Each hourly or manual start requires a fresh online PostgreSQL dump.
[Tranquil's module](nixos/services/tranquil-pds.nix) disables the independent
dump timer. A failed dump blocks upload. The snapshot includes
`/var/backup/postgresql/tranquil-pds.sql` and `/var/lib/tranquil-pds`
(including blobs and store). The local dump is disposable across reboots.
Tranquil stays online, so a blob deleted between the dump and upload can be
missing.

### Verify a PDS restore on sci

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
[read statement](nixos/modules/rustic/primary-reader.json) into that user's
existing OVH policy, preserving its bucket listing and other permissions.
Verify with `rustic -P "$profile" --no-cache check --read-data` under sci's
own credentials. This statement grants no delete access.

Use a disposable PostgreSQL 18 instance isolated from production, with a
`tranquil-pds` role and an empty database of the same name owned by it.
As its database administrator run
`psql -X -v ON_ERROR_STOP=1 -d tranquil-pds -f "$dest/var/backup/postgresql/tranquil-pds.sql"`.
Restore `$dest/var/lib/tranquil-pds` with the correct service ownership
before starting the isolated PDS. Use the matching original
[`tranquil_env`](#tranquil-pds-on-koi). Block outbound traffic during the
exercise and verify a known record and its blob before relying on backups.

### Vaultwarden database and attachments on scilo

Every hourly or manual start of `rustic-vaultwarden.service` uses SQLite's
online backup API to copy `/var/lib/bitwarden_rs/db.sqlite3`, including
committed WAL changes. It checks the `users` and `ciphers` tables, runs
`PRAGMA integrity_check` and copies the adjacent `attachments/` tree.
Both go into one `primary/` snapshot. A missing or wrong-sized attachment
referenced by the copied database fails the job before upload. Retry if a
deletion raced the copy. The root-only staging directory under
`/run/rustic-vaultwarden/` disappears when the job finishes. Revisit its
tmpfs space requirements if attachments grow substantially.

Rustic excludes Send files and RSA keys. The retired local job no longer
refreshes `/media/local/backup/vaultwarden`. Older OVH snapshots such as
`ffe71b07` cover only the database.

1. Review any existing policy for `rustic-scilo` before importing
   [scilo-writer.json](nixos/modules/rustic/scilo-writer.json) in OVH.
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

### Verify a Vaultwarden restore on sci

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

### Immich on scilo

The [Immich module](nixos/immich.nix) backs up metadata and media separately.
Scilo still dumps all PostgreSQL databases to `/media/local/backup/postgresql`
nightly. The two Borg jobs to Misaki have been retired. Only the Immich
database goes to OVH from this PostgreSQL instance.

| Label | Schedule on scilo | Contents and destination |
| --- | --- | --- |
| `immich` | Hourly at minute 10 | Fresh PostgreSQL 16 dump and `profile/` in BHS Standard `primary/` |
| `immich-media` | Daily at 03:10 | Original photos and videos in Paris Deep Archive, with Rustic metadata mirrored in BHS Standard under `archive/` |

Every media run requires a successful hot backup first. The metadata job
creates a private, uncompressed custom dump in `/run/rustic-immich/` and
reads it through `pg_restore` before upload. Systemd removes it after the
run. Check free space in `/run` as the database grows. Both jobs check
the `/media/data` mount and Immich's storage markers.

The media job covers `library/` and `upload/` under `/media/data/immich`,
including sidecars. Some motion photos have an original `*-MP.mp4` in
`encoded-video/`. Include those clips and the directory marker. Skip
generated transcodes, thumbnails and redundant database dumps. Recheck the
selection against `asset."originalPath"` after storage layout changes or
adding external libraries. Immich stays online, so files can change during
the backup. Keep the matching hourly snapshot from just before the media
run when restoring. A newer dump may refer to uploads absent from the archive.

#### Provision the archive

Scilo uses the same `RUSTIC_PASSWORD` and S3 credentials from
`secrets/scilo-rustic.env` for both repositories. Keep an offline copy of
the password. Koi also knows the primary password, so keep its S3 object
access scoped to `primary/`. The
[archive profile](nixos/modules/rustic/archive.toml) uses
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

#### Verify an Immich restore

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

### Archive retention

The [archive profile](nixos/modules/rustic/archive.toml) keeps 30 daily,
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

### Primary retention

The `[forget]` policy in `primary.toml` keeps 48 hourly, 30 daily, 12 weekly,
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

### Future backups on sci

1. **Review the selection.** No Rustic timer runs on sci. Cold Archive
   remains future work.

   | Policy | Proposed sources on sci |
   | --- | --- |
   | Primary, hourly to BHS and independently to Misaki | Documents, Desktop, personal projects in `~/workspace/projects` and `/srv/data/dev/workspace`, reviewed personal data under `/srv/data/Content/home` |
   | Primary, daily and before device changes | Home Assistant, Thread, Matter, Eufy, Bluetooth pairing state, necessary Google Home and Eufy credentials |
   | Archive, daily to BHS/Paris | Pictures, personal videos, original music projects and recordings in `/srv/data/Content`, selected screenshots and large original media |
   | Rebuild or omit | Nix store, programs, games, downloads, model weights under `/srv/data/dev/ai/models`, caches, logs, reproducible builds, disposable clones |

   Keep work trees out of personal backups unless explicitly approved. Keep
   local branches, stashes, unpushed commits, edits and untracked files for
   personal projects. Only omit verified disposable clones. Review ignored
   files before enabling Git-based exclusions. Stop a job if its source disk
   is missing, especially the NTFS mount at `/srv/data`.

2. **Capture application state consistently.** Use a root-owned service for
   an explicit selection from `/persist/var/lib/{hass,thread,matter-server,eufy-security,bluetooth}`
   and the two required files under `/persist/credentials`. Coordinate a short
   service stop, read-only Btrfs snapshot of `persist`, and restart before
   upload. Restart on failure too. Keep the HA configuration and pairing
   data together. Decide separately whether recorder history is worth keeping.
   Skip `/persist/var/log`, machine ID and live Tailscale identities. Keep
   host SSH keys and bootstrap credentials in a separate offline recovery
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

## Common Commands

Enter the dev shell first if direnv has not already done it:

```sh
nix develop
```

Format Nix files:

```sh
nixfmt <files...>
```

Evaluate the flake and run the checks for the current platform on a workstation.
The [profile checks](nix/checks.nix) evaluate minimal hosts through the same
constructors as the real machines. On x86_64 Linux they exercise the desktop
and server profiles. On Apple Silicon they exercise the Darwin workstation.
The full check on x86_64 Linux also runs the Prometheus alert tests.

```sh
nix flake check --no-build
nix flake check
```

To evaluate the other platform's profile checks without a remote builder,
run the relevant command below.

```sh
nix eval --raw .#checks.aarch64-darwin.darwin-profile.drvPath
nix eval --raw .#checks.x86_64-linux.desktop-profile.drvPath
nix eval --raw .#checks.x86_64-linux.server-profile.drvPath
```

Build a NixOS host without activating:

```sh
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
```

Build Darwin without activating:

```sh
nix build .#darwinConfigurations.fellow-sci.system
```

Switch the local NixOS host from its local checkout:

```sh
sudo nixos-rebuild switch --flake ~/.homelab#<host>
```

or, on newer checkouts:

```sh
sudo nixos-rebuild switch --flake ~/.setup#<host>
```

Switch `fellow-sci`:

```sh
sudo darwin-rebuild switch --flake ~/.homelab#fellow-sci
```

Switch the WSL2/Ubuntu Home Manager profile:

```sh
home-manager switch --flake ~/.homelab#sciyoshi
```

## Deployment and automation

- Comin deploys committed changes on [koi](#comin-on-koi), [sci](#comin-on-sci),
  [scilo](#comin-on-scilo), and
  [fellow-sci](#comin-on-fellow-sci). Check `comin status` on the target and
  suspend Comin before a manual switch.
- Other hosts use local rebuilds from their checkouts.
- flake input updates are separate from Comin deployment
- most edits happen on `fellow-sci` or `sci`
- `scilo` is mostly accessed over SSH for persistent services or one-off server
  work
- extend Comin to more remote NixOS hosts over time
- `sci` should remain easy to update locally because it is an interactive desktop
  and ML machine

## Secrets

SOPS recipients are scoped by file in `.sops.yaml`. Use `secrets.yaml` for
shared secrets and [`secrets/koi.yaml`](#koi-ovh-vps) for Koi. Keep Koi out
of the shared recipient list.

Hosts using the shared file derive age keys from:

```text
/etc/ssh/ssh_host_ed25519_key
```

For a new host that needs shared secrets, add its age recipient to the
shared rule in `.sops.yaml`, then update the file:

```sh
sops updatekeys secrets.yaml
```

Do not commit plaintext secrets.

## Cross-Architecture Builds

`misaki` is `aarch64-linux`. Building it from `x86_64-linux`
requires binfmt emulation or a remote builder. `scilo` currently has:

```nix
boot.binfmt.emulatedSystems = [ "aarch64-linux" ];
```

One way to enable qemu binfmt support on non-NixOS Linux:

```sh
sudo update-binfmts --package qemu-user-static --remove qemu-aarch64 /usr/bin/qemu-aarch64-static
sudo update-binfmts \
    --package qemu-user-static \
    --install qemu-aarch64 /usr/bin/qemu-aarch64-static \
    --magic '\x7f\x45\x4c\x46\x02\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x00\xb7\x00' \
    --mask '\xff\xff\xff\xff\xff\xff\xff\x00\xff\xff\xff\xff\xff\xff\xff\xff\xfe\xff\xff\xff' \
    --offset 0 \
    --credential yes \
    --fix-binary yes
```

## macOS Bootstrap

For `fellow-sci`, use Determinate Nix. The Darwin config enables
`determinateNix.enable = true`, so do not layer another Nix installer manager on
top of it.

Rough bootstrap:

```sh
# Install Homebrew first if needed:
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install Determinate Nix, then clone this repo:
git clone <repo-url> ~/.homelab
cd ~/.homelab

nix build .#darwinConfigurations.fellow-sci.system
./result/sw/bin/darwin-rebuild switch --flake .#fellow-sci
```

If `/run` is missing on a fresh macOS install:

```sh
echo "run	private/var/run" | sudo tee -a /etc/synthetic.conf
/System/Library/Filesystems/apfs.fs/Contents/Resources/apfs.util -t
```

## koi: OVH VPS

`koi` is the OVH VPS at `149.56.135.22` (IPv6 `2607:5300:205:200::b755`).
[`hosts/koi/default.nix`](hosts/koi/default.nix) selects the server profile
and services and sets access policy. The other files in that directory cover
the VPS infrastructure.

- [`hardware.nix`](hosts/koi/hardware.nix) configures the QEMU guest, serial
  console and BIOS GRUB with removable UEFI support. GRUB uses the main disk
  defined in [`disko.nix`](hosts/koi/disko.nix).
- [`networking.nix`](hosts/koi/networking.nix) configures `ens3` with IPv4
  DHCP and a static IPv6 address with an on-link gateway. It also configures
  DNS, Tailscale and the host firewall.
- [`disko.nix`](hosts/koi/disko.nix) defines the partitions, filesystems and
  initial snapshot. [`rollback.nix`](hosts/koi/rollback.nix) handles root
  restoration, recovery boot and host persistence.

The 40 GiB `/dev/sda` contains a BIOS boot partition, a 1 GiB ESP, and Btrfs
labelled `koi-btrfs`. The Btrfs subvolumes are `root`, `home`, `nix`, and
`persist`. Disko creates a read-only `blank` snapshot before installing NixOS.
The initrd restores `root` from `blank` on each boot, following the same pattern
as `sci`. `/home`, `/nix`, and `/persist` survive. Root's home, SSH host keys,
machine ID, NixOS/systemd state, Tailscale identity, and logs are persisted.

Rollback refuses to delete root if the blank snapshot is invalid or the
persistent ED25519 host key is missing. Choose GRUB's `no-rollback`
specialisation (or append `impermanence.disable=1` to the kernel command line)
for recovery. New service state must be added to `environment.persistence`.

Use `ssh sciyoshi@koi` over Tailscale. OpenSSH listens on `100.102.219.23`
and `fd7a:115c:a1e0::ad3a:db18` on port 22. Update both addresses in
`hosts/koi/default.nix` if Koi gets a new Tailscale identity. Public port 22
serves [Git via Knot](#tangled-knot-on-koi). Root SSH and password logins
are disabled. Agent forwarding and passwordless sudo remain available.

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

### PDS HTTPS on Koi

[`hosts/koi/default.nix`](hosts/koi/default.nix) selects
[`nixos/services/tranquil-pds.nix`](nixos/services/tranquil-pds.nix) and sets
`services.tranquil-pds.settings.server.hostname`. The service imports
[`nixos/services/pds-https.nix`](nixos/services/pds-https.nix) for Caddy and ACME.

In Cloudflare, keep `koi.sciyoshi.com` pointed at the VPS with A and AAAA
records. Both `pds` and `*.pds` are DNS-only CNAMEs to `koi.sciyoshi.com`.
NixOS ACME uses Cloudflare DNS-01 to issue one Let's Encrypt certificate for
both PDS names. It writes TXT records directly at `_acme-challenge.pds`
because the wildcard would otherwise point the challenge at `koi`.
If the token is IP-restricted, allow both public addresses listed above.

Caddy redirects HTTP to HTTPS and reloads after renewal. The firewall opens
TCP 80 and 443 and UDP 443 for HTTP/3. Both `/var/lib/acme` and
`/var/lib/caddy` survive root rollback. Only the ACME renewal units receive
the Cloudflare token through systemd credentials.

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

### Tranquil PDS on Koi

Caddy forwards to `127.0.0.1:3000`. Tranquil uses local PostgreSQL and
filesystem blobs with a 100 MiB per-blob limit. Both `/var/lib/postgresql`
and `/var/lib/tranquil-pds` survive reboot. [Provision and verify backups](#rustic-backups)
and preserve the keys needed to decrypt `secrets/koi.yaml` before relying on the account.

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

### Tangled Knot on Koi

Keep `git.sciyoshi.com` as a DNS-only CNAME to `koi.sciyoshi.com`. The name
is the Knot's identity. [Knot](nixos/services/tangled-knot.nix) uses the
PDS's public Caddy listeners with its own DNS-01 certificate and a loopback
backend on port 5555. On `ens3`, the firewall forwards IPv4 and IPv6 TCP
port 22 to Knot's port 2222 and blocks direct WAN connections to 2222.
Use Tangled's SSH clone URLs as shown. Remove any `Port 2222` override
for `git.sciyoshi.com` from client SSH settings.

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

### Fresh installation

For a fresh installation, first inspect the target disk and network, authorize
the homelab SSH key, and complete any provider-mandated password change. Keep
the temporary password outside Git (`passwd` is ignored). Stage the SSH host
keys and machine ID in a private directory with this layout:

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
[nixos-anywhere](https://github.com/nix-community/nixos-anywhere/blob/main/docs/quickstart.md):

```sh
nix flake check --no-build
nix build .#nixosConfigurations.koi.config.system.build.toplevel
# Destructive: repartitions /dev/sda on the target VPS.
nix run github:nix-community/nixos-anywhere -- \
  --flake .#koi --target-host debian@149.56.135.22 \
  --extra-files <extra-files>
```

Keep the homelab key available through `ssh-agent`. Nixos-anywhere generates
its own temporary installation key; passing an encrypted private key with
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

Installed and reboot-tested on 2026-11-17: the root marker disappeared while
markers in `/persist`, `/home`, `/nix`, and `/root` survived; machine ID and SSH
host identity were unchanged. IPv4/IPv6 Internet connectivity and passwordless
sudo were verified, with no failed services. The original installation checkout
is retained at `/home/sciyoshi/.homelab`; use `~/.setup` for the Comin workflow below.

### Monitoring on koi

Open [Grafana](https://grafana.sciyoshi.com) from the tailnet. Sign in as
`admin` with the initial password from the following command. Grafana generates
the password and its encryption key on first start. Both persist across reboots.

```sh
ssh sciyoshi@koi sudo cat /var/lib/grafana/admin-password
```

The [monitoring module](nixos/services/monitoring) provisions the
[deployment and backup dashboard](https://grafana.sciyoshi.com/d/deployments-backups),
[Host Overview](https://grafana.sciyoshi.com/d/host-overview) and the Prometheus
data source. Select a host in Host Overview for CPU, load, memory, swap,
pressure, disk space, disk I/O and traffic by interface.
Prometheus scrapes every 30 seconds and retains
up to 30 days of history with a 1 GB retention target. Alertmanager sends
failures and recoveries to the ACME contact through [Resend SMTP](https://resend.com/docs/send-with-smtp)
using the existing `resend_api_key`. Unresolved alerts repeat every 12 hours.

- Comin alerts cover failed evaluations, builds and activations on koi, sci and
  scilo, and GitHub fetch failures lasting 15 minutes. Check `comin status`
  and `journalctl -u comin` on the affected host. The dashboard shows each
  host's last observed commit and status. Short-lived changes between
  scrapes can be missed.
- Failed database copies and Rustic uploads raise alerts. Missing or stale
  success timestamps alert after 90 minutes for hourly jobs and 36 hours
  for the daily Immich archive. Verify OVH data with the
  [PDS](#verify-a-pds-restore-on-sci), [Vaultwarden](#verify-a-vaultwarden-restore-on-sci)
  and [Immich](#verify-an-immich-restore) restore checks.
- Less than 10% available disk space for 15 minutes alerts on writable
  filesystems. The exporter tracks `/`, `/boot` and mounts directly under
  `/media`, plus sci's separate `/srv/data` disk. The Btrfs root shares
  space with `/home`, `/persist` and `/nix`.
- Memory pressure alerts when at least one task stalls on memory for over
  10% of the time, measured over five minutes and sustained for ten minutes.
- Five minutes without either exporter triggers a host alert. A single
  failed scrape target or a failed backup collector alerts separately.
  This setup cannot send email while koi or its notification path is down.

Caddy binds Grafana to `100.102.219.23:443` and the PDS and Knot to the public
addresses. Koi's Prometheus, Alertmanager, exporters and Grafana backend
listen on loopback. Prometheus also scrapes sci and scilo over Tailscale on TCP
4243 (Comin) and 9100 (Node Exporter). The `comin-metrics` and `node-metrics`
sockets forward tailnet connections to the local exporters. To add another
NixOS host running Comin, import [exporters.nix](nixos/services/monitoring/exporters.nix),
set `homelab.monitoring.exporterIP` to its Tailscale IPv4 address and add its
MagicDNS name to `homelab.monitoring.peers` on koi.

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

When adding, moving or retiring a Rustic job, update
[the backup targets](nixos/services/monitoring/backup-targets.nix) and the
[alert tests](nixos/services/monitoring/rules.test.yml). The targets supply the
exporter unit filters, Prometheus alerts and Grafana thresholds. On x86_64
Linux, `nix flake check --no-build` compares the expected host and job names
with the Rustic jobs configured across all NixOS hosts.

To run the rendered alert tests alone on x86_64 Linux without sending email, use
`nix build --no-link -L .#checks.x86_64-linux.monitoring-rules`.

When moving the stack, keep [backup.nix](nixos/services/monitoring/backup.nix)
and the exporters on the backup host. Move the monitoring import, Grafana domain, sender and
scrape configuration to the new host. Set its `homelab.monitoring.tailnetIP`,
provide the Cloudflare and Resend secrets, and arrange private connectivity
to the exporters before changing the loopback targets. Keep the monitored
host's name on each target. Update the Cloudflare A record to the new Tailscale IP.

### Comin on koi

Koi runs [Comin](https://github.com/nlewo/comin). Both remotes use Comin's
default branches: `main` and `testing-koi`. Comin fetches GitHub every 300 seconds
and switches successful builds from `main` automatically, including
the next boot's configuration. No GitHub credentials are needed for this public
repository. Its repository, deployment history, and state live in
`/var/lib/comin`, persisted under `/persist`.

`/home/sciyoshi/.setup` is a separate editable checkout, owned by sciyoshi and
already persistent under `/home`. Comin polls it every 5 seconds. Commits on its
`testing-koi` branch take precedence while based on the latest `main` commit.
If there is no eligible local test, Comin checks GitHub's `testing-koi` branch,
then falls back to `main`. Testing branches activate with `test`, leaving the
boot default unchanged. Unsaved
or uncommitted edits do not deploy; switching the checkout's current branch does
not disable an existing `testing-koi` override. Comin fetches into its own
repository and never pulls, rebases, or overwrites this working tree.
If `~/.setup` is absent, Comin logs local fetch failures and uses the GitHub
remote; it does not create the checkout.

To edit on koi:

```sh
cd ~/.setup
git fetch origin
git switch testing-koi
git rebase origin/main
# Edit hosts/koi/default.nix, format, and validate before committing.
nixfmt hosts/koi/default.nix
sudo systemd-run --scope -p MemoryMax=2G -p MemorySwapMax=256M \
  nix eval --raw .#nixosConfigurations.koi.config.system.build.toplevel.drvPath
git add hosts/koi/default.nix
git commit -m 'feat(koi): describe the local change'
# Comin picks up the commit automatically; no push needed.
comin status
journalctl -u comin -f
```

Run the full `nix flake check --no-build` on the editing workstation, not this
4 GiB VPS: evaluating every host can exhaust its memory. Comin's service has a
2 GiB memory limit and 256 MiB swap limit to bound its own evaluations. These
limits do not cover builds performed separately by `nix-daemon`.

Upstream advancement can supersede a local testing branch; rebase the local
branch to test it again. Keep the local `main` branch as a clean
upstream baseline and make local changes on `testing-koi`. To return to upstream
while preserving the local experiment (start with a clean working tree):

```sh
cd ~/.setup
git fetch origin
git branch saved-koi-experiment testing-koi
git switch main
git merge --ff-only origin/main
git branch -f testing-koi origin/main
sudo systemctl restart comin
```

Use a fresh backup branch name each time. Reset the testing ref to the baseline
rather than deleting it: Comin's fetched refs can outlive deleted remote branches.
If GitHub's `testing-koi` has additional eligible commits, it will take over
instead; returning to `main` requires resetting that remote testing branch to
`main` too, after preserving any wanted work.
The restart works around a behavior observed with the pinned Comin 0.14.0:
after a local test, selecting an upstream commit that produces an earlier
system store path can be skipped as "already deployed", leaving the test
configuration active. Restarting Comin makes it compare against the active
deployment and reapply upstream. Check `comin status` and `/run/current-system`
after returning from a test. This behavior has not been patched locally.
`comin fetch` requests an immediate fetch; `comin suspend` / `comin resume` pause
and resume builds and deployments. Suspend Comin before manual
rebuilds to avoid concurrent activations. The local checkout is trusted
configuration that Comin activates as root; sciyoshi already has passwordless
sudo on this machine.

If Comin is restarted while suspended, its deployer can remain paused even
though the manager reports it is not suspended. Run `comin suspend` followed by
`comin resume` after the restart to clear both states, then `comin fetch`.

Push regular deployment changes to `main`. To test from another machine, push
commits based on the latest `main` to GitHub's `testing-koi`; an eligible local
testing branch still takes precedence.

Trial validation on 2026-11-17: local `testing-koi` commits were fetched and
activated with `test`, with the GRUB configuration unchanged. The five-minute
GitHub poll fetched and evaluated a newer upstream commit; this exposed the
already-deployed-path behavior above. The local smoke-test commit is saved on
`comin-smoke-test-2026-11-17` in koi's checkout.

### Comin on sci

Sci follows the [same workflow as scilo](#comin-on-scilo) with `testing-sci`.
On this desktop `~/.setup` links to `~/.homelab`. Recreate the link after a
fresh checkout if needed. Keep the checkout trusted. Comin can activate
commits from it as root without a sudo prompt. Suspend Comin before a
manual rebuild and resume it afterward.

```sh
comin status
comin suspend
sudo nixos-rebuild switch --flake ~/.homelab#sci
comin resume
```

Koi still checks sci while the desktop is asleep. After five minutes
offline, the host alert can fire even for a planned shutdown.

### Comin on scilo

Scilo, sci and koi share the [NixOS Comin module](nixos/services/comin.nix).
Each host sets `services.comin.machineId` to its own `/etc/machine-id`.
If you replace the machine, check this value before enabling deployments.
Comin keeps its state in `/var/lib/comin` under `/persist`.

Scilo polls GitHub every five minutes and switches to successful `main`
builds automatically. It also polls `~/.setup` every five seconds. Follow
the [koi workflow](#comin-on-koi) with `testing-scilo` for local or GitHub
tests. Create the branch from the latest `origin/main` before your first test.
An eligible local test takes precedence and leaves the boot default unchanged.
Comin leaves the editable checkout alone.

```sh
ssh sciyoshi@scilo 'comin status'
ssh sciyoshi@scilo 'sudo journalctl -b -u comin -n 40 --no-pager'
```

### Comin on fellow-sci

`fellow-sci` imports `darwin/modules/comin.nix`, which pulls in Comin's
nix-darwin module, and targets `darwinConfigurations.fellow-sci`. The host
supplies `services.comin.hostname`. Its remotes follow the same pattern as koi:
`/Users/sciyoshi/.setup` every 5 seconds, then the public GitHub repository every
300 seconds, using `main` and `testing-fellow-sci`. Only committed changes deploy;
Comin keeps its own repository and leaves the editable checkout alone. It does
not update flake inputs.

The root launchd daemon is `com.github.nlewo.comin`. State is in `/var/lib/comin`
and logs are in `/var/log/comin.log`. Its control socket uses the macOS `admin`
group, so administrators can use `comin status`, `comin suspend`, and
`comin resume`. The metrics exporter listens only on `127.0.0.1`. Determinate Nix
continues to manage the Nix installation. The daemon's PATH uses
`/nix/var/nix/profiles/default/bin` because Comin's upstream module references
`nix.package`, which is unavailable with Determinate's `nix.enable = false`.
Standard macOS utility directories are included too: the legacy `activate-user`
script needs `grep` before the main activation script sets up its own PATH.

For the first activation, commit this setup to `main` or an eligible
`testing-fellow-sci` branch before starting the daemon, so the revision it fetches
contains its own configuration. Validate and review the diff first:

```sh
cd ~/.setup
nix flake check --no-build
nix build .#darwinConfigurations.fellow-sci.system
# Run only after approving the activation:
sudo darwin-rebuild switch --flake .#fellow-sci
comin status
tail -f /var/log/comin.log
```

Suspend Comin before manual Darwin switches and resume it afterward. The removed
Claude automation should stay disabled to avoid concurrent activations.

Darwin testing branches still run full activation, including Home Manager,
Homebrew, and macOS settings; they do not provide NixOS's boot-menu fallback.
Comin 0.14.0 skips `activate-user` when the target nix-darwin build omits it.
If the running daemon still requires the script, install the newer daemon
with one manual Darwin switch. Check Full Disk
Access for `/usr/local/libexec/comin-launcher` before resuming deployments.

The already-deployed-path issue described above also needs checking when returning
from a local test. Preserve the experiment and reset the testing ref to `main`
using the same branch procedure, substituting `fellow-sci` for `koi`. For a daemon
restart on macOS, use:

```sh
sudo launchctl kickstart -k system/com.github.nlewo.comin
```

If the daemon was suspended before the restart, run `comin suspend` followed by
`comin resume` to clear the persisted deployer suspension. Check `comin status`
and `readlink /run/current-system` to confirm the intended configuration is active.
Automatic deployment verified on 2026-11-17: both remotes fetch, the admin-group
control socket works, and Comin fetched, evaluated, built, and switched local
`main` commit `3c83de4`. Homebrew and Home Manager activation completed, the active
system path matches the built output, and Comin restarted itself and resumed
polling. The existing GUI login agent still sets the same session variables.

The initial automatic activation failed at nix-darwin's App Management check for
`/Applications/Nix Apps`: a system daemon does not inherit the terminal's macOS
privacy permissions. macOS's TCC log recorded a
`kTCCServiceSystemPolicyAllFiles` (Full Disk Access) denial for Comin's executable.
Granting access to that executable resolved the denial.

Full Disk Access for an ad-hoc signed binary follows its code hash, so granting
it to Comin's store path broke on every Comin update. launchd now starts Comin
under `/usr/local/libexec/comin-launcher`, built from
`overlays/comin-launcher.c`. The launcher spawns Comin as a child, so macOS
attributes Comin's file access to the launcher. Activation installs the launcher
and replaces it only when its source changes, not when the compiler or Comin
changes.

To grant the daemon permission, open System Settings > Privacy & Security >
Full Disk Access, click `+`, use Command-Shift-G to select
`/usr/local/libexec/comin-launcher`, and enable it. Granting access to the
terminal alone does not cover this system daemon. Regrant access only after
editing the launcher source; activation prints a reminder when it installs a new
launcher. Restart Comin after granting permission. Apply daemon configuration
changes with a manual Darwin switch. Clear any old suspension as described
above, then check `comin status` and the log to verify activation.

GUI environment variables are set only by the existing `session-environment`
login agent. Using `launchd.user.envVariables` also runs `launchctl setenv`
during system activation; from Comin's background session that targets the system
launchd domain, which System Integrity Protection blocks. Keeping these settings
in the GUI login agent preserves the values and lets background activation finish.

Comin can log a missing `/run/booted-system` on Darwin. This message was also
present during a successful automatic switch.
