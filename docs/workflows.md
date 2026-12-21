# Development and deployment workflows

Run commands from the repository root unless noted. The repository does not define a separate unit-test suite.

## Validation

Enter the development shell with:

    nix develop

The shell provides `nixfmt-tree`, `statix`, `deadnix`, `sops`, and `age`. The flake formatter is `nixfmt-tree`; it also provides the `treefmt` command.

### Format and inspect locally

Apply formatting:

    nix fmt

Check formatting without modifying files, then run static analysis:

    nix develop -c treefmt --ci
    nix develop -c statix check
    nix develop -c deadnix --fail .

These commands do not build or activate the NixOS system. Fix findings deliberately and review the diff; do not treat automated lint suggestions as permission to make broad or unrelated changes.

Statix has one project-level exception: the `repeated_keys` rule is disabled in `statix.toml` because it flags intentional dotted NixOS module option paths. All other Statix rules remain enabled.

### Canonical validation

Run all declared checks:

    nix flake check

The flake exposes four checks:

- `formatting`: runs `treefmt --ci` with the pinned `nixfmt-tree` formatter.
- `statix`: runs Statix against the repository's Nix source.
- `deadnix`: fails when unused Nix code is found.
- `nixos-irkalla`: builds the NixOS system toplevel for `irkalla`.

To evaluate the flake and check definitions without building their derivations:

    nix flake check --no-build

To build one check independently:

    nix build .#checks.x86_64-linux.formatting
    nix build .#checks.x86_64-linux.statix
    nix build .#checks.x86_64-linux.deadnix
    nix build .#checks.x86_64-linux.nixos-irkalla

A successful evaluation is not a successful build; a successful build is not a deployment. Neither nix flake check nor nix build activates the system.

### GitHub Actions

`.github/workflows/ci.yml` runs `nix flake check --print-build-logs` on every pull request, every push to `main`, and manual dispatch. The workflow uses a hosted ubuntu-24.04 runner, read-only repository permissions, and commit-pinned GitHub Actions. It uses the repository's locked flake inputs and their nixpkgs package versions. The only credential is the ephemeral read-only GITHUB_TOKEN used for GitHub fetches; no custom secrets or deployment credentials are configured.

The workflow builds the same four checks as the local canonical command. The GitHub Actions job is named `Nix flake checks`. It passed on PR #8 and again after the PR was merged to `main` (2026-12-20). The active repository `Default` ruleset applies to the default branch and requires `Nix flake checks` before merging. The workflow does not deploy, switch, or activate the host.

`nix flake check --no-build` is useful for a quick evaluation, but it is not a substitute for the full CI build.

## Updating inputs

Update flake inputs through the `system` CLI while working on a feature branch:

```sh
system update
git diff -- flake.lock
```

The command refuses to update on `main`, refuses a detached HEAD, and refuses when `flake.lock` already has staged or unstaged changes. It runs `nix flake update` in the configured system flake directory and changes the lock file only. It does not build or activate the host. Review the lockfile changes and the resulting dependency versions before committing.

For a targeted input update, use the native command from the flake directory, for example `nix flake lock --update-input sops-nix`; review both `flake.nix` and `flake.lock`. This also does not deploy. See [secrets](secrets.md) for encrypted secret editing and recipient management.

## Service image updates

Container image updates are separate from NixOS and flake updates. Use `system update` to change flake inputs and `system switch` to activate a reviewed checkout; neither operation updates container images.

Use the **services** CLI for container lifecycle operations:

~~~sh
services status
services check
sudo services update miniflux
sudo services update --all
sudo services rollback miniflux
sudo services update --database miniflux-db
~~~

Application updates and rollbacks create a Rustic backup before restarting a container. **update --all** updates applications only. Database updates require the explicit **--database** selector and an interactive confirmation; database image rollback is not automated. See [System operations — Service lifecycle and image management](operations.md#service-lifecycle-and-image-management) for behavior, limitations, and recovery guidance.

The service CLI does not change the NixOS configuration or activate a system generation. Its image manifest is generated from the evaluated OCI container configuration. Container tags remain **latest**, but their pull policy is **missing** so ordinary restarts reuse the local image; explicit pulls happen through the CLI.

## Deployment

NixOS maintenance is exposed through the `system` CLI:

```sh
system build
system switch
system generations
```

`system build` builds the current checkout without activation. `system switch` builds and activates the configured `irkalla` configuration and never updates flake inputs. It requires authorization to deploy and prompts for privilege escalation. Do not run it until the corresponding changes have been reviewed and merged.

The intended deployment workflow is:

1. Create a feature branch.
2. Run `system update` to update inputs; this modifies `flake.lock` only.
3. Review the lockfile diff and commit the update.
4. Run formatting, Statix, Deadnix, flake evaluation, and build checks.
5. Open a pull request and wait for CI.
6. Merge the pull request.
7. Update the host checkout to the merged commit.
8. Run `system switch` on Irkalla.
9. Verify the active generation, bootloader entries, failed units, containers, and backups.

CI remains read-only. It does not update inputs, activate configurations, roll back generations, or run cleanup.

## Recovery and rollback

Use `system generations` to inspect installed system profile generations. The current generation is marked by Nix. The listing does not establish that every generation has a valid systemd-boot entry or complete ESP artifacts.

`system rollback` activates the previous generation. `system rollback GENERATION` activates a selected installed generation. Both commands display the available generations and require an exact interactive confirmation. Activation changes the system profile and boot default; it does not restore persistent application data or reverse database migrations.

If the current system cannot boot, use the systemd-boot menu to select an available older entry. The entry must still exist and reference valid files on the ESP; a Nix profile generation alone is insufficient. Verify the bootloader entries after the next planned deployment/bootloader rebuild.

For cleanup, run `system clean` to preview the configured policy, then `system clean --apply` to confirm and execute it. The policy retains five generations and all generations newer than four days across profiles. Cleanup also removes stale GC roots and unreachable store paths, so generations and development environments outside the retention policy may no longer be recoverable. Do not run cleanup as a substitute for backup verification.

This repository does not define application-level recovery procedures; persistent service data recovery is documented in [operations](operations.md) and [backup and recovery](backup-recovery.md).
