# Homelab

My NixOS, nix-darwin and Home Manager configurations. I usually work from
`fellow-sci` or `sci` and keep a local checkout on each host for testing.

[Comin](docs/deployment.md) automatically activates successful builds from
`main` on the Mac and all three x86 Linux hosts. A host can also test commits
from its own `testing-<hostname>` branch. Flake updates are separate.

## Machines and profiles

| Configuration | Platform | Role |
| --- | --- | --- |
| [fellow-sci](hosts/fellow-sci/default.nix) | `aarch64-darwin` | Mac laptop with Homebrew |
| [sci](hosts/sci/default.nix) | `x86_64-linux` | Desktop, local inference and Home Assistant |
| [scilo](hosts/scilo/default.nix) | `x86_64-linux` | Home server, media, automation and backups |
| [koi](hosts/koi/default.nix) | `x86_64-linux` | OVH VPS, Tranquil PDS, Tangled Knot and monitoring |
| [misaki](hosts/misaki.nix) | `aarch64-linux` | Raspberry Pi in Montreal, Borg backup target |
| [homeConfigurations.sciyoshi](home/standalone.nix) | `x86_64-linux` | Standalone Ubuntu and WSL2 profile |

[flake.nix](flake.nix) delegates to the [platform constructors](nix/).
Hosts select [NixOS](nixos/profiles/) or [Darwin](darwin/profiles/) profiles
and optional modules. [Home Manager](home/) shares user settings across
platforms. Module comments explain service-specific choices and workarounds.

## Runbooks

- [Build and bootstrap](docs/builds.md) covers checks, host setup, SOPS, ARM builds and macOS.
- [Deployment and recovery](docs/deployment.md) covers Comin, local tests, manual switches and returning to `main`.
- [Backups and restores](docs/backups.md) covers Rustic, recovery checks and retention.
- [Monitoring](docs/monitoring.md) covers dashboards, alerts and adding hosts.
- [Desktop operations](docs/sci.md) covers root recovery and running Glimmer on `sci`.
- [Home Assistant](docs/home-assistant.md) covers pairing, cameras, Funnel and Google Home on `sci`.
- [Koi operations](docs/koi.md) covers VPS installation, access, key recovery, PDS and Git hosting.
