# Secrets and credentials

## Current status

BookOrbit and Miniflux credentials are stored in the encrypted `secrets/secrets.yaml` file. The file is tracked in the repository and contains SOPS ciphertext, not plaintext credentials. `secrets/.sops.yaml` defines the recipient used to encrypt it.

The configured recipient uses a post-quantum age format. Its unusual length is intentional; do not replace it with a conventional short `age1…` recipient. Encryption and decryption require age/SOPS tooling compatible with this recipient format.

The credentials that were previously present in Nix source have been rotated. Rotation protects the services from use of those former values, but does not erase them from Git history, existing clones, backups, or system generations created while the old values were in use. History cleanup is a separate decision and is not required for routine secret editing.

The NixOS configuration expects the host's private age identity at `/var/lib/sops-nix/key.txt`. The repository does not establish whether that file is currently provisioned correctly on the host; verify its presence, permissions, and ability to decrypt before relying on a deployment. Keep private identities outside the repository and Nix store.

## File layout and configuration

```text
secrets/
├── .sops.yaml       # SOPS creation rule and configured public recipient
└── secrets.yaml     # encrypted service credentials

modules/nixos/
└── secrets.nix      # runtime secret declarations and host identity path
```

The flake imports the sops-nix NixOS module. `modules/nixos/secrets.nix` configures:

- `sops.age.keyFile = "/var/lib/sops-nix/key.txt"`
- `sops.age.generateKey = false`
- `sops.useSystemdActivation = true`
- `secrets/secrets.yaml` as the default encrypted input file.

An assertion requires the encrypted file to exist before the host configuration can be built. When it exists, sops-nix declares the runtime secrets and materializes them under `/run/secrets` during system activation.

The encrypted file contains these logical keys:

- `bookorbit_postgres_password`
- `bookorbit_jwt_secret`
- `bookorbit_setup_bootstrap_token`
- `miniflux_postgres_password`
- `miniflux_admin_password`
- `miniflux_database_url`

The BookOrbit PostgreSQL password is declared twice so it can be mounted with the appropriate ownership for the application and database containers. This is one encrypted value, not two separate credentials.

## Recipient and recovery management

The current SOPS creation rule contains one configured post-quantum age recipient. Treat that value as public encryption metadata; never commit the corresponding private identity. Do not manually reformat or replace the recipient. Use the compatible age/SOPS implementation that was used to create the encrypted payload.

The host identity is expected at `/var/lib/sops-nix/key.txt`, outside the repository and Nix store. It should be root-owned with mode `0400`, in a root-owned directory with mode `0700`. Keep a secure backup of the private identity and test recovery decryption.

The current creation rule does not show a separate recovery recipient. Consider adding an independently stored recovery identity and its public recipient, then re-encrypt/update the file and test recovery before depending on it. Do not assume a recovery path exists merely because the encrypted file is committed.

## Editing secrets

Edit the encrypted file from the `secrets/` directory:

```sh
cd secrets
sops edit secrets.yaml
```

SOPS decrypts the file for the editor and re-encrypts it when saved. Ensure the editor and any temporary-file handling are appropriate for sensitive data. Never print decrypted YAML to the terminal or logs, and never commit a plaintext version of the file.

When changing recipients, update `.sops.yaml` using the compatible recipient format, then use the appropriate SOPS key-update operation and review the encrypted diff. Confirm that every intended private identity can decrypt the result before removing an old recipient.

Because Nix flakes read Git-visible source, ensure the encrypted file is included in the repository when evaluating the configuration. The file must contain ciphertext only.

## Runtime delivery

### BookOrbit

The application container receives read-only secret files for its PostgreSQL password, JWT signing secret, and setup bootstrap token. It uses the application's `POSTGRES_PASSWORD_FILE`, `JWT_SECRET_FILE`, and `SETUP_BOOTSTRAP_TOKEN_FILE` interfaces. The corresponding direct variables are set to empty strings as required by the application's current configuration.

The application copies are owned by UID/GID `1000:1000`; the database copy of the PostgreSQL password is owned by UID/GID `999:999`. All declared files use mode `0400` and are mounted read-only.

### Miniflux

Miniflux reads `DATABASE_URL_FILE` and `ADMIN_PASSWORD_FILE`. Its complete database URL is stored as the encrypted `miniflux_database_url` value; Nix does not assemble the URL from a password. The PostgreSQL container separately reads `miniflux_postgres_password` through `POSTGRES_PASSWORD_FILE`.

The Miniflux application secret files are owned by UID/GID `65534:65534`; the PostgreSQL password file is owned by UID/GID `999:999`. All declared files use mode `0400` and are mounted read-only.

The Miniflux database URL must contain URI-encoded user/password components. Keep its embedded database password synchronized with `miniflux_postgres_password`.

### Systemd ordering and rotation behavior

The BookOrbit and Miniflux container units require and start after `sops-install-secrets.service`. Secret declarations request restarts only for the container units that consume the changed material.

File-based delivery keeps secret contents out of Nix store paths and generated container environment values. It does not make secrets inaccessible to the application or database processes: they can read their mounted files and may retain values in memory.

Changing an encrypted PostgreSQL password file does not change the password of a role in an already-initialized database. Likewise, changing Miniflux's `ADMIN_PASSWORD_FILE` does not by itself change an existing application account. Credential rotation must coordinate the application/database state with the SOPS value and service configuration. The previous exposed credentials have been rotated; future rotations should follow the same coordinated approach.

## Adding a service secret

1. Add the value to the encrypted YAML using SOPS; never put it in a Nix expression.
2. Declare it in `modules/nixos/secrets.nix` with the correct owner, group, mode, and affected `restartUnits`.
3. Mount the runtime path read-only in the service module and use the application's supported file-based interface.
4. Add `Requires=` and `After=` dependencies on `sops-install-secrets.service` for units that consume the file.
5. Update this document and [operations](operations.md) if runtime behavior, data dependencies, or exposure changes.

Never read secret contents during Nix evaluation, interpolate them into ordinary Nix strings, or include them in systemd/container environment values.
