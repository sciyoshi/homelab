# Home Assistant on sci

This guide covers the [native service](../nixos/services/home-assistant/)
on `sci`. [Scilo runs a separate container](../nixos/homeassistant.nix).
**Provision the [Google Home key](#google-home) before switching.**
The [Eufy bridge](#eufy-security) also needs local credentials.
Use the [deployment guide](deployment.md) for activation.

## Zigbee

Use the ConBee II for Zigbee Home Automation (ZHA). Keep the ZG-808Z
dedicated to [Thread](#thread-and-matter).

After activating the NixOS configuration, open Settings → Devices & services
in Home Assistant and configure the discovered ConBee II, or add **Zigbee Home
Automation** manually. Select this stable serial path.

```text
/dev/serial/by-id/usb-dresden_elektronik_ingenieurtechnik_GmbH_ConBee_II_DE2234146-if00
```

If radio detection fails, select **deCONZ** as the radio type. Complete the
setup, then add devices through ZHA while putting each device into pairing
mode. Zigbee state is stored in Home Assistant's existing persisted directory.
Only one service can use the adapter at a time.

See [Zigbee Home Automation](https://www.home-assistant.io/integrations/zha/).

### Desk Knob

The [automation](../nixos/services/home-assistant/automations.nix) handles a
single press while HA is running. It controls Floor Lamp, Asano Lamp and
Casper Glow. Unavailable lights do not count as on.

Before enabling this automation, remove Floor Lamp from the ZHA **Office
Lights** group (group 2), and remove any direct on/off binding from Desk Knob
to the outlet. Direct control would change the outlet before HA evaluates the
three lights. Keep both devices paired to ZHA.

In Developer tools → Events, listen for `zha_event` and press the knob once.
The automation accepts `toggle` (command mode) or `remote_button_short_press`
(event mode), from endpoint 1, cluster 6. HA must receive this event. Group
membership alone does not establish that. Confirm event delivery and the
absence of direct outlet control before switching the NixOS configuration.
A press with all three off should turn them all on. Repeat with only one
on and confirm that all three turn off. Rotation and long presses are ignored.

## Thread and Matter

Keep `sci` awake for the [border router](../nixos/services/home-assistant/thread-matter.nix)
to operate. Local IPv6 and multicast must work. An IPv6 internet connection
is optional. Check [devices.nix](../hosts/sci/devices.nix) for the radio path,
baud rate and LAN interface. The radio should report
`OPENTHREAD/1.4.0-Koenkk-2025.3.1`.

The ZG-808Z USB stick (CC2652P1 + CH340C) is dedicated to Thread. It was flashed
with `CC1352P2_CC2652P_launchpad_ot_rcp_2025_3_1.hex` from
[Koenkk's OpenThread RCP release 2025.3.1](https://github.com/Koenkk/OpenThread-TexasInstruments-firmware/releases/tag/2025.3.1).
The write passed CRC verification. The stock dump in
`~/zigbee-firmware-backup/zg808z-stock.bin` failed CRC verification.
**Do not rely on it for recovery.** Keep firmware backups out
of this repository.

Keep `/var/lib/thread`, `/var/lib/matter-server` and HA state together under
`/persist`. Losing the network or pairing credentials may require pairing
devices again. If Matter Server runs without listening on port 5580,
[check the certificate workaround](../overlays/matter-server.nix).

After activation, commission the device from the desktop.

1. Check `systemctl status otbr-agent matter-server` and
   `journalctl -u otbr-agent -u matter-server -b`.
2. In Home Assistant, add **OpenThread Border Router** under Settings → Devices
   & services with URL `http://127.0.0.1:5583`. On first setup, HA creates a new
   Thread network if no preferred dataset exists. Keep network keys in
   service state and out of Nix configuration.
3. Add **Matter**, choose an existing/custom Matter server, and enter `ws://127.0.0.1:5580/ws`.
4. In the Thread settings, make the new network preferred. Check that
   `sudo ot-ctl state` reports `leader` or `router` before pairing.
5. For pairing directly from `sci`, open `http://127.0.0.1:5580` in its browser.
   Matter Server's dashboard has **Commission node → Commission new Thread
   device**. Local Bluetooth commissioning is enabled on adapter `hci0`.
6. Obtain the active Thread dataset with `sudo ot-ctl dataset active -x`.
   Copy only the hexadecimal line into **Thread dataset**, then select **Set
   Thread Dataset**. This value contains network keys. Keep it out of the repo.
7. Put the KAJPLATS bulb in pairing mode near the desktop, enter its printed
   Matter setup code in **Pairing code**, and select **Commission**. After
   commissioning, the bulb should appear in HA's Matter integration. This
   desktop pairing path has been verified with the Asano Lamp KAJPLATS bulb.

Phone pairing is also available through the Companion app. First send the
preferred Thread network credentials to the phone. Android uses Settings →
Companion app → Troubleshooting → Sync Thread credentials. iPhone uses the
Thread settings → Send credentials to phone. Then use **Add Matter device**
and scan the bulb's QR code while connected to the home LAN.

See [OpenThread Border Router integration](https://www.home-assistant.io/integrations/otbr/),
[Thread setup](https://www.home-assistant.io/integrations/thread/),
[Matter pairing](https://www.home-assistant.io/integrations/matter/).

## Eufy Security

[The integration and bridge](../overlays/eufy-security.nix) come from the flake.
Update them with `nix flake update eufy-security eufy-security-ws`.
No HACS install is needed.

Create a separate Eufy account, share the home/devices with it with admin access,
and log into that account in the Eufy app once to accept the invitation. Provision
its credentials locally, outside Git and the Nix store.

```sh
sudo install -d -m 0700 /persist/credentials
sudo test -e /persist/credentials/eufy-security.json || \
  sudo install -m 0600 /dev/null /persist/credentials/eufy-security.json
sudoedit /persist/credentials/eufy-security.json
```

Use this JSON structure, replacing the placeholders and setting `country` to
the account's two-letter country code (`CA` for Canada).

```json
{
  "username": "EUFY_ACCOUNT_EMAIL",
  "password": "EUFY_ACCOUNT_PASSWORD",
  "country": "CA"
}
```

The service remains stopped until this file exists. After activating the NixOS
configuration and saving the credentials, run `sudo systemctl restart eufy-security`.
Systemd supplies a private credential copy. Bridge tokens and station state
persist under `/persist/var/lib/eufy-security`. Credential changes require a restart.

In Home Assistant, add **Eufy Security** under Settings → Devices & services,
using host `127.0.0.1` and port `3000`. Set its GO2RTC host option to `127.0.0.1`.
Complete any CAPTCHA or two-factor challenge through the integration's
reauthentication prompt. Enable device push notifications in Eufy's app for
events. The E340 doorbell and eufyCam 3C cameras are discovered from the shared
account. Live video may need the camera's Start P2P Stream action and consumes
battery while active.

Start and stop live video with `camera.turn_on` and `camera.turn_off`.
Leave **No stream in HA** disabled. Browser playback uses CPU on `sci`
without changing recording quality. For stalls check
[go2rtc and FFmpeg](../nixos/services/home-assistant/eufy.nix) and
[the H.264 patch](../overlays/eufy-security-h264.patch).

Front Door live-stream quality is set to Low in Eufy. Auto repeatedly stalled
in testing. If it sends a brief 4K burst and then the bridge reports no data,
reapply Low even if the integration already displays that value, then start a
fresh stream.

Check `journalctl -u eufy-security -u go2rtc -u home-assistant`.
See [Eufy Security integration](https://github.com/fuatakgun/eufy_security)
and [bridge](https://github.com/bropat/eufy-security-ws).

## Tailscale Funnel

**Funnel makes the HA web service public.** Normal HA authentication
still applies. The [ha-tailscale container](../nixos/services/home-assistant/funnel.nix)
has a separate personal-tailnet identity, `ha-sci`. It persists under
`/persist/var/lib/ha-tailscale` so the desktop can switch accounts independently.
Use a one-time browser login after activation.

1. In HA **Settings → System → Network → HTTP server**, enable **Trust
   X-Forwarded-For** and add **127.0.0.1** to **Trusted proxies**. Save and confirm
   the settings after HA restarts, within the five-minute confirmation window.
   HA 2026.8+ stores these settings in the UI. Adding an `http:` YAML block is
   no longer the supported way to manage them.
2. Authenticate the dedicated node using your **personal** Tailscale account.

   ```sh
   sudo nixos-container run ha-tailscale -- tailscale up \
     --hostname=ha-sci --accept-dns=false --accept-routes=false
   ```

   Open the printed login URL, choose the personal tailnet, and approve the
   device if required. For unattended operation, disable key expiry for
   **ha-sci** in Tailscale's Machines page. Otherwise reauthentication will be
   needed when the node key expires.
3. The `ha-funnel` service retries until the node is connected. View its output.

   ```sh
   sudo nixos-container run ha-tailscale -- journalctl -u ha-funnel -n 30
   ```

   If it prints a Funnel enablement URL, open it and approve HTTPS/Funnel for
   the personal tailnet. That tailnet needs MagicDNS, HTTPS certificates, and
   the `funnel` node attribute. The service retries automatically. To restart it manually, run

   ```sh
   sudo nixos-container run ha-tailscale -- systemctl restart ha-funnel
   sudo nixos-container run ha-tailscale -- tailscale funnel status
   ```

4. Use the actual HTTPS URL printed by Funnel, normally
   `https://ha-sci.<personal-tailnet>.ts.net`, for Google Home's authorization,
   token, and fulfillment URLs. Test the HA login page from a phone on cellular
   with Tailscale disabled, then verify it still works after switching the
   desktop client to work.

Funnel runs in the foreground under systemd, so stopping `ha-funnel` removes
the endpoint. It restarts on container boot. To stop public access temporarily, run

```sh
sudo nixos-container run ha-tailscale -- systemctl stop ha-funnel
```

To disable it persistently, remove the container's `ha-funnel` service from
`nixos/services/home-assistant/funnel.nix` and switch. Do not run
`tailscale logout` or delete its state unless deliberately replacing this
node's identity.

See [Tailscale Funnel](https://tailscale.com/docs/features/tailscale-funnel),
[Funnel CLI](https://tailscale.com/docs/reference/tailscale-cli/funnel), and
[HA HTTP settings](https://www.home-assistant.io/integrations/http/).

## Google Home

The manual Google Home integration uses project `saint-hubert-0dba4` and the
public endpoint `https://ha-sci.platypus-locrian.ts.net`. It exposes all entities
supported by HA's Google Assistant integration and reports their state to
Google. Each additional HA installation should use its own project.

In Google Cloud, select that same project, enable the **HomeGraph API**, and
create a service account under **IAM & Admin → Service Accounts**. Following
the HA setup guide, give it **Service Account Token Creator**, then create a
JSON key under **Keys → Add key → Create new key**.

Install the downloaded file **before switching this configuration**.

```sh
sudo install -d -m 0700 /persist/credentials
sudo install -o root -g root -m 0600 "$HOME/Downloads/YOUR_DOWNLOADED_KEY.json" \
  /persist/credentials/google-home.json
```

[The service](../nixos/services/home-assistant/google.nix) reads a private
systemd credential at startup. Keep the key out of Git and the Nix store.
Set up [Funnel](#tailscale-funnel) before linking the Google Home app.

After switching, check `journalctl -u home-assistant` for setup errors. In the
Google Home app, use **Add → Works with Google Home**, select the integration
listed as `[test] <integration name>`, and log in to HA. Assign the imported
devices to the appropriate Google Home and rooms, then try “Hey Google, close
the Living Room curtains.” On Android Gemini, enable Google Home in its
Connected Apps settings if it is not already enabled.

After changing exposure settings and switching, say “Hey Google, sync my
devices” or run `google_assistant.request_sync` in HA's Developer Tools →
Actions to refresh the devices available in Google Home.

If Google Home briefly shows the previous state after a command, review
[the HA overlay](../overlays/home-assistant-google.nix) and
[the upstream issue](https://github.com/home-assistant/core/issues/125793)
when upgrading HA.

See [Home Assistant's manual Google Assistant setup](https://www.home-assistant.io/integrations/google_assistant/#manual-setup-if-you-dont-have-home-assistant-cloud).
