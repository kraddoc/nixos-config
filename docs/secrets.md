# Secrets and credentials

## Current status

BookOrbit and Miniflux no longer contain credential values in their active Nix service modules. `modules/nixos/secrets.nix` integrates sops-nix and the service modules refer to runtime files. The encrypted payload `secrets/secrets.yaml`, valid age recipients, and the host's private age identity are not present yet.

The BookOrbit and Miniflux credentials formerly in Nix source are treated as compromised. Removing their literals from the working tree does not remove them from Git history, existing clones, backups, or any system generations built from the old configuration. No credentials have been rotated and no Git history has been rewritten.

**Do not activate this configuration until secret provisioning is complete.** The container units require `sops-install-secrets.service`; sops-nix creates that unit when secret declarations are active. Since the encrypted file is currently absent, the container units cannot start successfully. This deliberate fail-closed dependency prevents them from starting with missing secret files.

## Design and file layout

```text
secrets/
├── .sops.yaml       # age public-recipient rule; currently has two placeholders
└── secrets.yaml     # encrypted YAML to be added after recipient setup

modules/nixos/
└── secrets.nix      # runtime secret declarations and Miniflux URL template
```

The flake imports the official `sops-nix` NixOS module in `hosts/irkalla/default.nix`. `modules/nixos/secrets.nix` sets `/var/lib/sops-nix/key.txt` as the age identity path, disables automatic key generation, and uses systemd activation. It only declares a SOPS input file and outputs when `secrets/secrets.yaml` exists.

The intended encrypted YAML contains these logical keys; values must be transferred from a controlled source without printing them or writing a plaintext file into the repository:

- `bookorbit_postgres_password`
- `bookorbit_jwt_secret`
- `bookorbit_setup_bootstrap_token`
- `miniflux_postgres_password`
- `miniflux_admin_password`

BookOrbit's existing database password is one logical entry, with two runtime copies for different container UIDs. The old Miniflux database URL and PostgreSQL password were checked in memory and match; one `miniflux_postgres_password` entry is used by PostgreSQL and the generated database URL.

SOPS encrypts the data before it is tracked. At NixOS activation, sops-nix decrypts it using the host identity and places restricted files under `/run/secrets`; the Miniflux database URL template is rendered at `/run/secrets/miniflux-database-url`. Secret values are not read during Nix evaluation and do not enter Nix derivations or generated container environment values. The implementation follows the documented sops-nix NixOS module, `sops.secrets`, `sops.templates`, and `sops.age.keyFile` interfaces ([sops-nix README](https://github.com/Mic92/sops-nix/blob/master/README.md), [sops-nix options](https://dl.thalheim.io/)).

## Age recipients and host identity

`secrets/.sops.yaml` has placeholders for two **public** age recipients:

1. A dedicated recipient for the NixOS host.
2. A personal recipient for recovery and administration.

Replace both placeholders with real `age1…` public recipient keys before encrypting. Do not put age private identities, SSH private keys, or decryption credentials in this repository. No valid recipient keys were available when this integration was prepared; the placeholders are not valid keys.

The NixOS host identity is expected at `/var/lib/sops-nix/key.txt`, outside the repository and Nix store. Provision it out of band with root ownership and mode `0400` (the containing directory should be root-owned and mode `0700`). Keep a separate encrypted/offline backup and test that recovery material can decrypt the repository secrets. Keep the personal recovery identity in a separate protected location with its own secure backup. Never copy private identities into shell history, logs, issue trackers, or command output.

The encrypted payload can be created once both public recipients are available. The host identity must also be provisioned before activation. The old credentials must be carried forward unchanged for this migration; rotation is a separate operation requiring explicit coordination with the persistent databases and application accounts.

To create an identity locally, keep the output file outside the repository and use a restrictive umask. `age-keygen -o` writes the private identity to the named file and reports only its public recipient; `age-keygen -y` can print the public recipient later. See the [age command documentation](https://github.com/FiloSottile/age#readme).

```sh
sudo install -d -o root -g root -m 0700 /var/lib/sops-nix
sudo sh -c 'umask 077; age-keygen -o /var/lib/sops-nix/key.txt'
sudo chown root:root /var/lib/sops-nix/key.txt
sudo chmod 0400 /var/lib/sops-nix/key.txt
sudo age-keygen -y /var/lib/sops-nix/key.txt
```

Generate the personal recovery identity separately on an administration machine, in its own protected location. Copy only each public `age1…` recipient into `secrets/.sops.yaml`. Never copy either identity file into the repository.

## Creating and editing the encrypted file

After replacing the recipient placeholders and confirming the host/recovery identities are safely stored, create `secrets/secrets.yaml` from a trusted source of the existing values. Run from the repository root:

```sh
cd secrets
(
  stty -echo
  trap 'stty echo' EXIT
  sops encrypt \
    --filename-override secrets.yaml \
    --input-type yaml \
    --output-type yaml \
    > secrets.yaml
)
```

Paste the YAML document to standard input while terminal echo is disabled, then signal end-of-input. The SOPS command uses `.sops.yaml` in the current directory and encrypts according to its `secrets.yaml` rule. The input is not placed in a plaintext file. Populate exactly the five keys listed above; do not change existing credentials as part of this migration. SOPS documents this stdin and filename-override flow in its [advanced usage guide](https://getsops.io/docs/usage/advanced/).

Because Nix flakes read Git-visible source, make sure the encrypted file is added to the repository index before evaluating the configuration. The file must contain ciphertext only; do not evaluate or build a configuration from a plaintext YAML file.

For later edits, run `cd secrets && sops edit secrets.yaml`. To change recipients, update `.sops.yaml`, then run `cd secrets && sops updatekeys secrets.yaml` and review the encrypted-file diff. Make sure the public keys in the creation rule correspond to the private identities kept by the host and recovery administrator. See SOPS's [key management guide](https://getsops.io/docs/usage/key-management/) for `updatekeys` behavior.

Do not use commands that print decrypted YAML to the terminal or logs. Do not add a plaintext `secrets.yaml` to Git. The current `secrets/` directory intentionally has only the recipient template until valid keys and encrypted content are supplied.

## Service delivery

### BookOrbit

The application container mounts runtime copies of its PostgreSQL password, JWT signing secret, and setup bootstrap token read-only. It uses the documented `POSTGRES_PASSWORD_FILE`, `JWT_SECRET_FILE`, and `SETUP_BOOTSTRAP_TOKEN_FILE` interfaces. BookOrbit's current documentation requires the corresponding direct variables to be present but empty when their `_FILE` alternatives are used. The database container uses the official PostgreSQL-compatible image's `POSTGRES_PASSWORD_FILE` interface. See [BookOrbit's secret-file configuration](https://github.com/bookorbit/bookorbit-site/blob/main/src/content/docs/installation.md) and [environment example](https://raw.githubusercontent.com/bookorbit/bookorbit/main/.env.example).

The app's secret files are owned by its configured UID/GID 1000; the database copy is owned by UID/GID 999. All secret files are mode `0400` and mounted read-only.

### Miniflux

The Miniflux application reads `DATABASE_URL_FILE` and `ADMIN_PASSWORD_FILE`. sops-nix builds the database URL template at runtime from `miniflux_postgres_password`; the database container reads that same logical value through `POSTGRES_PASSWORD_FILE`. The admin secret is owned by the current Miniflux container UID/GID 65534; verify this if the `latest` image changes. See the [Miniflux manual](https://miniflux.app/miniflux.1.html) and the [official PostgreSQL image documentation](https://github.com/docker-library/docs/blob/master/postgres/README.md).

The configured `CREATE_ADMIN` option creates the initial account; changing `ADMIN_PASSWORD_FILE` does not by itself rotate a password in an already-initialized Miniflux database. Rotate the application account through a verified application-supported procedure, not by editing only the secret.

Each affected Podman systemd unit has `Requires=` and `After=` dependencies on `sops-install-secrets.service`. Secret declarations and templates request restarts of only the relevant container unit when their material changes. Do not print service environments or decrypted files while debugging.

File-based delivery keeps the secret contents out of Nix store paths and generated container environment variables. It does not make values invisible at runtime: the application/database process can read its mounted secret, and a process may retain the value in memory. The official PostgreSQL entrypoint also consumes `POSTGRES_PASSWORD_FILE` to initialize PostgreSQL; host root and the container's privileged control path remain trusted.

## Adding a future service secret

1. Add a new logical key to the encrypted YAML using SOPS; never add its value to a Nix expression.
2. Declare the key in `modules/nixos/secrets.nix` with the correct owner, group, `0400` mode, and affected `restartUnits`.
3. Refer to the runtime file path in the service module and mount it read-only, or use an application-supported `_FILE` interface/runtime template.
4. Add a `Requires=`/`After=` dependency on `sops-install-secrets.service` for any unit that consumes the path.
5. Update this document and the operations page if runtime behavior, data dependencies, or exposure changes.

Never read secret contents during Nix evaluation, interpolate them into ordinary Nix strings, or include them in systemd/container environment values.

## Rotation and incident response

The existing values were exposed through tracked source and Git history and should be rotated. Rotation was intentionally not performed in this integration task. Coordinate each change with the service/database state: database credentials may require updating the database role and both containers together; the Miniflux admin credential must be changed in the persisted application account; changing signing/bootstrap material may have application-specific effects. Verify backups and a recovery procedure before a separately approved rotation.

Removing current source literals does not remediate Git history. History cleanup, if chosen, requires separate coordination and does not replace credential rotation. Do not force-push or rewrite history as part of routine secret setup.

## Pending maintainer setup

- Supply the host and personal public age recipient keys and replace the two placeholders in `secrets/.sops.yaml`.
- Provision the host private identity at `/var/lib/sops-nix/key.txt` with restrictive ownership and permissions; securely back it up.
- Create and commit only the encrypted `secrets/secrets.yaml` using the existing credential values, without exposing them in terminal output or plaintext files.
- Evaluate and build the resulting configuration, then schedule deployment separately. Do not switch or restart services until secret availability is verified.
- Plan credential rotation and decide separately whether Git history cleanup is warranted.
