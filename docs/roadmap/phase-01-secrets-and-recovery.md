## Phase 1 — Secrets and recovery

**Status: Complete**

See [Secrets and credentials](../secrets.md).

Recorded implementation and verification:

- SOPS integration and encrypted service secrets are present.
- Two independent native post-quantum age identities are configured as recipients.
- The primary host identity was tested successfully.
- The recovery identity was tested successfully.
- The recovery identity retrieved from Filen was tested successfully.
- Private identities are kept outside the repository and Nix store.
- Runtime secret delivery through sops-nix is documented.

**Residual operational observation:** independent retrieval of Bitwarden credentials from a clean replacement machine was not explicitly demonstrated in the secrets documentation. Retain this as an observation, not an open Phase 1 task.
