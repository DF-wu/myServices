# MuxRelay in ChatStack

Run one gateway and a dedicated, password-protected Redis on the default network.
Only the gateway publishes a port. Redis stays internal and shared Valkey is unchanged.

[Upstream](https://github.com/Gululu8023/muxrelay/blob/main/deploy/README.md) builds
`latest` from `main` for Linux amd64. At review, the Compose and configuration
templates on `main` matched [v1.4.0](https://github.com/Gululu8023/muxrelay/releases/tag/v1.4.0).
The tag can move independently of this stack. Check the
[upstream template](https://github.com/Gululu8023/muxrelay/blob/main/deploy/config.example.yaml)
and pending migrations before pulling a newer build.

## Before merging

Portainer polls `master`. Prepare the database, bind sources and stack variables before
merging so the next sync can start the gateway. For an existing installation, back up
the database, private config and entire data directory, including Veil keys and mappings,
before startup runs migrations.

1. Generate three independent passwords privately with `openssl rand -hex 24`.
   Database and Redis passwords must be 16–128 bytes without control characters.
2. For a fresh database, run `psql -X -d postgres -f bootstrap.sql` once as a cluster
   administrator on the shared PostgreSQL 18 cluster. Enter the database password at the prompt.
   [The script](bootstrap.sql) creates a clean database from `template0` without
   modifying either template. The database uses UTC and the gateway uses Asia/Taipei.
3. Under ChatStack's application data directory, create `muxrelay/`. Install
   [config.example.yaml](config.example.yaml) there as `config.yaml` (root, group 10001,
   mode 0640). Create `data/` and `logs/` owned by 10001:10001 with mode 0700.
   The template sends the upstream OpenAI residency header (`us`). Set
   `openai.residency` to `null` to omit it.
4. Set `admin.default_password` only in the private host copy. Use at least 12 strong
   characters without `$`. Every start validates it, but only initial creation of
   `muxadmin` uses it. Change the password after first login. Editing the file
   does not reset the account.
5. Use the MuxRelay section of [ChatStack/.env](../.env) as a template. Git supplies
   blank entries. Set `MUXRELAY_DATABASE_PASSWORD` to the password from step 2 and
   `MUXRELAY_REDIS_PASSWORD` to the independent Redis password in Portainer's stack
   Environment. If importing a private copy, import only the MuxRelay entries to avoid
   overwriting existing settings with unrelated blanks. Never commit populated files.
   `docker compose config` and `docker compose pull` work without these passwords.
   At startup, the gateway requires both passwords and Redis requires its own.
   A missing or empty required password prevents that process from starting.
   Leave `MUXRELAY_DATABASE_URL` blank
   for the shared database. Keep passwords out of URLs and leave all four store
   strings empty in the private `config.yaml`. The gateway reads them from its environment.

The Redis server, health check and gateway use the same Redis password. Restrict
access to Portainer, Docker metadata and rendered Compose output, including Redis
command arguments.

## Operations and recovery

Leave `MUXRELAY_BIND_IP` blank for loopback (the default). For remote sign-in,
prefer HTTPS through a trusted reverse proxy, an encrypted VPN, or an SSH tunnel.
With the loopback default, run this on the client and open
`http://127.0.0.1:43072/login` there while the tunnel is active.

```sh
ssh -N -L 127.0.0.1:43072:127.0.0.1:43072 user@host
```

For direct LAN access, set `MUXRELAY_BIND_IP` to the host's private LAN address
in Portainer's stack Environment. The UI and API share port 43072. Binding to a
LAN address does not limit which clients can connect. Restrict access separately.
HTTP does not encrypt passwords, API tokens, or session traffic. Use direct
HTTP only if you trust the entire network path. Sign in at
`http://<LAN-IP>:43072/login`.

The internal endpoint remains `muxrelay:8080` on the default network.
The image probes `/healthz` with a five-minute startup allowance.
Wait for `GET /readyz` to return 204 before routing traffic.

Redis disables AOF and automatic snapshots. A tmpfs mount keeps `/data` ephemeral.
Restarts reset sign-in sessions, cooldowns and affinity. Lost active leases may
cancel requests, and in-flight OAuth exchanges may require reauthorization.

The gateway depends on `chatstack-postgres-pgvector` (PostgreSQL 18) and uses
that host by default. The reviewed image includes `pg_dump` 18. If the service
is renamed, update both `muxrelay.depends_on` and the default database URL.
An optional `MUXRELAY_DATABASE_URL` override changes only the connection.
A stale dependency still fails Compose validation.

## Upgrading from v1.3.0

- **Migration 0006 is one-way.** It updates prompt guard validation and the incident
  workflow view. The admin UI cannot roll back to v1.3.0 afterward. Restore the
  pre-upgrade database with the matching gateway and UI files to return to that version.
- Local rules decide blocks from the latest user instruction. History, system messages
  and tool output are diagnostic only. External review settings are ignored and removed
  on the next successful settings save. Enforced blocks and explicit upstream policy
  rejections create incidents even without session restrictions. Ordinary refusals do not.
- Admin clients must send `targetVersion` for rollback and restart, read forecasts by
  `period` instead of a fixed count, and act on incidents instead of ordinary logs.
  Candidate rules no longer support `generate`.
