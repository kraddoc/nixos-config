## Phase 4 — CI and configuration validation

**Status: Complete**

The purpose of this phase is to catch configuration mistakes before they are merged into main. The checks validate source formatting, common Nix issues, flake evaluation, and whether the Irkalla system configuration can be built. They do not test runtime service behavior and do not deploy the host.

### Existing baseline

The repository already provides:

- nixfmt-tree as its flake formatter and in the development shell.
- statix and deadnix in the development shell.
- checks.nixos-irkalla, which exposes the Irkalla system toplevel derivation.
- Local workflow documentation in [workflows](../workflows.md).

Before this phase, the formatter and static-analysis tools were not declared as flake checks, and no GitHub Actions workflow existed.

### Selected implementation

- Add named flake checks for formatting (`treefmt --ci`), Statix, and Deadnix, using packages from the flake's locked nixpkgs.
- Disable only Statix's `repeated_keys` style rule because it flags intentional dotted NixOS module option paths; keep all other rules enabled.
- Preserve the existing `nixos-irkalla` system build check.
- Make `nix flake check` the canonical command that evaluates and builds all four checks.
- Add GitHub Actions for pull requests, pushes to main, and manual runs. CI will run the same full flake check on ubuntu-24.04.
- Pin third-party Actions to immutable commit SHAs and configure Dependabot to propose updates.
- Keep CI read-only: no secrets, deployment credentials, system activation, or extra cache service.

### Implementation checklist

- [x] Reinspect the current flake, development shell, agent instructions, and local workflow.
- [x] Select named flake checks and the full-build-on-every-PR policy.
- [x] Add named formatting, Statix, and Deadnix flake checks (evaluation and build verification pending CI).
- [x] Add the GitHub Actions workflow and pinned action update configuration.
- [x] Update local workflow instructions, contributor guidance, and this roadmap.
- [x] Run CI on the pull request and resolve implementation and baseline findings; all four checks passed on PR #8 (2026-12-20).
- [x] Configure `Nix flake checks` as a required status check in the active `Default` ruleset for `main`.

### CI evidence

- Pull-request CI run [50632796917](https://github.com/kraddoc/nixos-config/actions/runs/50632796917) on commit `a348103041a543116704dd7ed7a4392824ff21bb` completed successfully on 2026-12-20.
- The run passed formatting, Statix, Deadnix, and the Irkalla system toplevel build.
- PR [#8](https://github.com/kraddoc/nixos-config/pull/8) was merged on 2026-12-20 as merge commit `f027871d3bcd4641b180881ce971015604c546cd`.
- Post-merge CI run [50635068870](https://github.com/kraddoc/nixos-config/actions/runs/50635068870) on the merge commit completed successfully; all four checks passed again.
- The active repository `Default` ruleset applies to `main` and requires the `Nix flake checks` status.

### Completion criteria

- Formatting, Statix, and Deadnix run as named flake checks.
- The existing Irkalla system toplevel builds successfully.
- GitHub Actions runs the complete check on every pull request and push to main.
- The CI result is configured as a required check for merging.
- Local instructions and CI behavior agree, and the result is documented.
