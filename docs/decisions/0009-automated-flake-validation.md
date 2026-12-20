# ADR-0009: Automated flake validation as a merge gate

- Record created: 2026-12-20
- Status: Accepted; implemented and verified in GitHub Actions

## Context

The repository configures the NixOS host `irkalla`. Configuration mistakes should be detected consistently before changes are merged into the default branch. Local formatting and static-analysis tools existed, as did the Irkalla system toplevel build check, but these checks were not all exposed as named flake checks and were not automatically enforced on pull requests.

The validation must not deploy or activate the host. CI should use the repository's locked flake inputs and avoid access to deployment credentials or runtime secrets.

## Decision

- **Confirmed:** expose four checks through `nix flake check`: formatting (`treefmt --ci`), Statix, Deadnix, and the Irkalla NixOS system toplevel build.
- **Confirmed:** run the complete flake check in GitHub Actions for every pull request, every push to `main`, and manual dispatch.
- **Confirmed:** run CI on `ubuntu-24.04`, pin third-party Actions to immutable commit SHAs, and configure Dependabot to propose Action updates.
- **Confirmed:** require the `Nix flake checks` status in the active repository `Default` ruleset for the default branch.
- **Confirmed:** keep CI read-only. It does not access custom secrets or deployment credentials and does not switch, activate, or deploy the host.
- **Confirmed:** disable only Statix's `repeated_keys` rule because it flags intentional dotted NixOS module option paths; all other Statix rules remain enabled.

## Alternatives

- **Local checks without CI:** not selected because validation would depend on each contributor remembering to run the same commands.
- **CI as an optional status:** not selected; a successful validation result is required before merging into the default branch.
- **Separate CI workflows for individual tools:** not selected; one canonical `nix flake check` keeps local and hosted validation aligned.
- **Deployment from CI:** explicitly excluded. Building the system toplevel is validation, not authorization to activate the host.

## Consequences

- Pull requests and pushes to `main` receive the same four-check validation.
- The required status check prevents merging when the CI result is missing or unsuccessful.
- Local contributors can run the same validation with `nix flake check`.
- The CI workflow validates the configuration build but does not test runtime service behavior or prove that a newly built generation has been activated.
- Action updates are proposed through Dependabot and remain reviewable changes.

## Evidence

- **Confirmed:** PR [#8 — Automated NixOS configuration checks](https://github.com/kraddoc/nixos-config/pull/8) merged on 2026-12-20 as `f027871d3bcd4641b180881ce971015604c546cd`.
- **Confirmed:** pull-request workflow run [50632796917](https://github.com/kraddoc/nixos-config/actions/runs/50632796917) passed all four checks on commit `a348103041a543116704dd7ed7a4392824ff21bb`.
- **Confirmed:** post-merge workflow run [50635068870](https://github.com/kraddoc/nixos-config/actions/runs/50635068870) passed all four checks on the merge commit.
- **Confirmed:** the active `Default` ruleset targets the default branch and requires the `Nix flake checks` status.
- **Confirmed:** the merged workflow and flake checks do not deploy or activate the host.
