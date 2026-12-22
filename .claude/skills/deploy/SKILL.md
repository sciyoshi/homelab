---
name: deploy
description: Deploy reviewed homelab changes through Comin on managed hosts or local rebuilds on other hosts.
---

# Deploy

Deploys are side-effectful and touch remote systems. **Always confirm with
the user before activating.** Build first, surface the diff, then deploy.

## Pre-flight (always)

1. Check git state — clean or obvious about uncommitted changes:
   ```sh
   git status
   git diff
   ```
2. Evaluate the flake:
   ```sh
   nix flake check --no-build
   ```
3. Confirm which host(s). If ambiguous, ask.

## Comin on managed hosts

Build the target first using the commands below. See [deployment and recovery](../../../docs/deployment.md)
for testing and rollback. Pushing to `main` can activate all four Comin hosts.
Committing to a host's local `testing-<hostname>` branch can also
trigger activation. Get explicit approval before either action.

Check `comin status` on the target. Use `ssh sciyoshi@koi` over Tailscale and
`sudo` for administrative commands. Verify the deployed commit and active
system path. Suspend Comin before an approved manual switch and restore its
previous state afterward.

## Darwin: `fellow-sci`

```sh
# Build first, so eval + build errors surface before activation:
nix build .#darwinConfigurations.fellow-sci.system

# Then switch (needs sudo):
sudo darwin-rebuild switch --flake .
```

After activation, a quick sanity check:

```sh
darwin-rebuild --list-generations | tail -3
```

If something goes wrong, roll back:

```sh
sudo darwin-rebuild switch --rollback
```

## NixOS

Build on a compatible workstation or configured Linux builder. Use binfmt or
an ARM builder for `aarch64-linux`. Keep full flake checks off the 4 GiB VPS.

```sh
nix build .#nixosConfigurations.<host>.config.system.build.toplevel
```

For manual activation, run the rebuild from the target's checkout, for example
on the desktop:

```sh
sudo nixos-rebuild switch --flake .#sci
```

## After a deploy

- Spot-check the service(s) that were touched (e.g. `systemctl status <svc>`
  over SSH).
- If the change added/removed a sops secret, verify it decrypted
  (`systemctl status sops-nix.service` on the host).
- Commit any follow-up fixes separately with `fix(<host>):` prefix.

## What NOT to do

- Don't activate without the user's explicit go-ahead.
- Don't deploy with uncommitted changes unless the user said "yes I know, just
  push it".
- Don't bypass a failing flake check.
- Don't force-push or rewrite history on `main` to clean up a botched deploy —
  commit a fix forward.
