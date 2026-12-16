# Secrets and credentials

## Current exposure

Credential values are present directly in Nix source and must be treated as exposed. This page intentionally names files and options only.

- `modules/nixos/services/self-hosted/bookorbit.nix`
  - Local variables: `bookorbitJwtSecret`, `bookorbitSetupToken`, `bookorbitDbPassword`.
  - Container environment options: `POSTGRES_PASSWORD`, `JWT_SECRET`, `SETUP_BOOTSTRAP_TOKEN`.
- `modules/nixos/services/self-hosted/miniflux.nix`
  - Container environment options: `DATABASE_URL`, `ADMIN_PASSWORD`, `POSTGRES_PASSWORD`.
  - `DATABASE_URL` includes database authentication material.

No secret values are reproduced here. Removing a literal from the current tree does not remove it from prior Git objects, clones, backups, or any Nix store artifacts built from it.

## Required actions

1. Rotate the affected application and database credentials. Treat existing credentials as compromised.
2. Verify which running services, generated units, and Nix store paths may contain the old values.
3. Assess Git history remediation. Rewriting shared history requires coordination with all users and remotes; rotation is still required even if history is rewritten.
4. Keep secret-management implementation as a separate maintainer-approved task. No SOPS, agenix, or other solution is selected or implemented by this documentation change.

## Requirements for future changes

- Do not add plaintext credentials to Nix files, documentation, examples, command lines, logs, or review comments.
- Do not print secret-bearing options with evaluation or debugging commands.
- Use placeholders in examples and refer to the file and option name when documenting a secret.
- Keep secret handling out of Git-tracked source once the separate implementation is approved.
- Review service environment configuration and generated artifacts for accidental disclosure.

Rotation, Git-history remediation, and secret-management implementation were not performed as part of this documentation task.
