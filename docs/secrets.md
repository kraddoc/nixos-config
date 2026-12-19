# Secrets and credentials

## Current status

BookOrbit and Miniflux credentials are stored in the encrypted `secrets/secrets.yaml` file. The file is tracked in the repository and contains SOPS ciphertext, not plaintext credentials. `secrets/.sops.yaml` defines the recipients used to encrypt it.

The creation rule currently contains **two independent native post-quantum age recipients**: the primary host identity and a separately generated recovery identity. Both identities have been tested successfully against the current encrypted file. The recovery identity was also downloaded from Filen and tested successfully. The private identities are not stored in this repository.

The configured recipients are **native post-quantum age recipients**. Their unusually long values are intentional, not malformed. They use the `age1pq1` prefix and the ML-KEM-768 + X25519 hybrid key-encapsulation mechanism. Do not replace them with conventional short X25519 `age1…` recipients or truncate/reformat them. See [age's post-quantum key documentation](https://github.com/FiloSottile/age#post-quantum-keys) and the [age v1.3.0 release notes](https://github.com/FiloSottile/age/releases/tag/v1.3.0).

The credentials that were previously present in Nix source have been rotated. Rotation protects the services from use of those former values, but does not erase them from Git history, existing clones, backups, or system generations created while the old values were in use. History cleanup is a separate decision and is not required for routine secret editing.

The NixOS configuration expects the primary host's private age identity at `/var/lib/sops-nix/key.txt`. A matching post-quantum identity begins with `AGE-SECRET-KEY-PQ-1`. The host identity has been verified against the configured primary recipient and used successfully to decrypt the encrypted secrets file. Keep private identities outside the repository and Nix store.

## File layout and configuration

```text
secrets/
├── .sops.yaml       # SOPS creation rule and configured public recipients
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

The encrypted file contains the service credentials listed below. Add `miniflux_config_api_key` with SOPS before activating the Miniflux configuration service. The four `rustic_...` keys are required by the Rustic backup module, which is enabled through the storage composition on `irkalla`; keep them present while that module is enabled:

- `bookorbit_postgres_password`
- `bookorbit_jwt_secret`
- `bookorbit_setup_bootstrap_token`
- `miniflux_postgres_password`
- `miniflux_admin_password`
- `miniflux_database_url`
- `miniflux_config_api_key` — dedicated API key for declarative Miniflux presentation settings.
- `rustic_filen_email`, `rustic_filen_password`, and `rustic_filen_api_key` — Filen credentials used by the Rustic backup module.
- `rustic_repository_password` — independent password encrypting the Rustic backup repository.

The BookOrbit PostgreSQL password is declared twice so it can be mounted with the appropriate ownership for the application and database containers. This is one encrypted value, not two separate credentials.

## Post-quantum age format and tooling

The long recipients in `secrets/.sops.yaml` are the expected native age encoding for post-quantum hybrid public keys:

- Public recipient prefix: `age1pq1`.
- Private identity prefix: `AGE-SECRET-KEY-PQ-1`.
- Key encapsulation: ML-KEM-768 combined with X25519 (X-Wing).
- Native command-line support: age v1.3.0 and later. age v1.4.0 makes post-quantum keys the default for new key generation.

The recipients are much longer than classic X25519 age recipients because they encode the larger hybrid public keys. Their length is not, by itself, evidence of corruption. The `secrets/secrets.yaml` SOPS metadata records the configured recipients and an age stanza of type `mlkem768x25519`.

This is a hybrid construction combining ML-KEM-768 with X25519. Follow age's supported recipient policy rather than attempting to mix post-quantum and legacy classic recipients: current age documentation states that a file cannot be encrypted to both post-quantum and classic keys.

Use an age implementation with native post-quantum support (age v1.3.0 or later) for key generation and inspection. age v1.4.0 makes post-quantum keys the default and warns when legacy non-post-quantum keys are used. The SOPS executable used for encryption/decryption must also include an age library version that understands the `age1pq1` recipient type. The encrypted file currently records SOPS metadata version `3.13.3`; still verify the actual SOPS executable used on the host rather than assuming that a development-shell version and the runtime version are identical. A separate `age-plugin-pq` is not required when using native age support.

Generate a post-quantum identity outside the repository. With age v1.3.0, `-pq` explicitly selects the post-quantum hybrid; age v1.4.0 and later use it by default:

```sh
umask 077
age-keygen -pq -o /secure/path/age-pq-identity.txt
age-keygen -y /secure/path/age-pq-identity.txt
```

The first command creates the private identity; the second prints its public recipient. Compare the output with the intended recipient in `secrets/.sops.yaml`. Do not paste the private identity into chat, terminal logs, shell history, or the repository. Provision the primary host identity at `/var/lib/sops-nix/key.txt` with root ownership and mode `0400`, in a root-owned directory with mode `0700`.

To test that the configured identity and installed SOPS executable can decrypt the tracked file without displaying plaintext, run on the host:

```sh
sudo env SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt \
  sops decrypt --output /dev/null secrets/secrets.yaml
```

A successful exit verifies decryption with that identity and that SOPS executable. It does not prove that the service containers are healthy or that the secrets have been deployed. Do not substitute `sops decrypt secrets/secrets.yaml` in a logged session: that prints plaintext to standard output.

## Recipient and recovery management

The SOPS creation rule contains two independently generated post-quantum age recipients:

- **Primary identity:** stored on the host at `/var/lib/sops-nix/key.txt`.
- **Recovery identity:** its off-host backup is stored in Filen Cloud Storage. A local working copy may also exist, but the host copy is not the only recovery copy.

The public recipients in `secrets/.sops.yaml` are encryption metadata and are safe to commit. Never commit either private identity. Keep the recovery identity available in Filen and protect access to the Filen account. The recovery copy downloaded from Filen has been tested successfully against `secrets/secrets.yaml`.

For disaster recovery, Bitwarden is the intended independent store for Filen login credentials and the Rustic repository password. Filen is the off-host store for the age recovery identity. The recovery identity and both configured identities have previously decrypted the tracked payload successfully. However, accessing Bitwarden and retrieving those entries from a clean replacement machine has not yet been demonstrated; intended storage does not prove retrievability. The Filen API key used by rclone is held in the SOPS payload and is available only after successful age decryption. See [backup and recovery](backup-recovery.md) for the dependency map, temporary rclone setup, and clean-machine checklist.

To verify the primary identity:

```sh
sudo env SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt \
  sops decrypt --output /dev/null secrets/secrets.yaml
```

To verify a recovery identity downloaded from Filen, substitute the path to the downloaded private identity:

```sh
SOPS_AGE_KEY_FILE=/path/to/sops-recovery.txt \
  sops decrypt --output /dev/null secrets/secrets.yaml
```

Both commands should exit successfully without printing secret contents. Keep the downloaded recovery identity in a private location and remove temporary copies when finished.

When changing recipients, update `.sops.yaml` and run the appropriate SOPS key-update operation (for example, `sops updatekeys -y secrets/secrets.yaml`) using an identity that can currently decrypt the file. Review the encrypted diff, then test decryption independently with every identity that should retain access. Do not remove an old recipient until the replacement identity has been tested.

## Editing secrets

Edit the encrypted file from the `secrets/` directory:

```sh
cd secrets
sops edit secrets.yaml
```

SOPS decrypts the file for the editor and re-encrypts it when saved. Ensure the editor and any temporary-file handling are appropriate for sensitive data. Never print decrypted YAML to the terminal or logs, and never commit a plaintext version of the file.

When changing recipients, update `.sops.yaml` using the compatible post-quantum recipient format, then use the appropriate SOPS key-update operation and review the encrypted diff. Confirm that every intended private identity can decrypt the result before removing an old recipient.

Because Nix flakes read Git-visible source, ensure the encrypted file is included in the repository when evaluating the configuration. The file must contain ciphertext only.

## Runtime delivery

### BookOrbit

The application container receives read-only secret files for its PostgreSQL password, JWT signing secret, and setup bootstrap token. It uses the application's `POSTGRES_PASSWORD_FILE`, `JWT_SECRET_FILE`, and `SETUP_BOOTSTRAP_TOKEN_FILE` interfaces. The corresponding direct variables are set to empty strings as required by the application's current configuration.

The application copies are owned by UID/GID `1000:1000`; the database copy of the PostgreSQL password is owned by UID/GID `999:999`. All declared files use mode `0400` and are mounted read-only.

### Miniflux

Miniflux reads `DATABASE_URL_FILE` and `ADMIN_PASSWORD_FILE`. Its complete database URL is stored as the encrypted `miniflux_database_url` value; Nix does not assemble the URL from a password. The PostgreSQL container separately reads `miniflux_postgres_password` through `POSTGRES_PASSWORD_FILE`.

The Miniflux application secret files are owned by UID/GID `65534:65534`; the PostgreSQL password file is owned by UID/GID `999:999`. All declared files use mode `0400` and are mounted read-only.

The Miniflux database URL must contain URI-encoded user/password components. Keep its embedded database password synchronized with `miniflux_postgres_password`.

The additional `miniflux_config_api_key` is a Miniflux user API key used only by the host-side `miniflux-configure.service`. It is materialized as `/run/secrets/miniflux-config-api-key`, owned by root with mode `0400`, and passed to the service through a systemd credential. It is not mounted into either container and is not placed in the service environment or Nix store. Create it in Miniflux under **Settings → API Keys**, then add it to the encrypted file with `sops edit secrets/secrets.yaml`. The key must exist before activating the new declaration.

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
