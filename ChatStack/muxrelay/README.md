# MuxRelay in ChatStack

Run one gateway and a dedicated, password-protected Redis on the default network.
Neither service publishes a port. MuxRelay requires Redis authentication, so this
keeps shared Valkey unchanged.

The official `latest` image follows successful [main builds](https://github.com/Gululu8023/muxrelay/blob/main/deploy/README.md)
for Linux amd64. At review, its revision matched [v1.4.0](https://github.com/Gululu8023/muxrelay/releases/tag/v1.4.0).
The only subsequent main change updated release metadata. Check the
[upstream template](https://github.com/Gululu8023/muxrelay/blob/main/deploy/config.example.yaml)
and pending migrations before pulling a newer build. The tag can advance independently of this stack.

## Before merging

Portainer polls `master`. Prepare the database, bind sources and stack variables before
merging so the next sync can start the gateway. For an existing installation, back up
the database, private config and entire data directory, including Veil keys and mappings,
before startup runs migrations.

1. Generate three independent passwords privately with `openssl rand -hex 24`.
   Database and Redis passwords must be 16–128 bytes without control characters.
2. For a fresh database, run `psql -X -d postgres -f bootstrap.sql` once as a cluster
   administrator on PostgreSQL 17. Enter the database password at the prompt.
   [The script](bootstrap.sql) uses the pristine `template0` to bypass a collation
   version mismatch in `template1`. It leaves both templates unchanged. The database
   uses UTC and the gateway uses Asia/Taipei.
3. Under ChatStack's application data directory, create `muxrelay/`. Install
   [config.example.yaml](config.example.yaml) there as `config.yaml` (root, group 10001,
   mode 0640). Create `data/` and `logs/` owned by 10001:10001 with mode 0700.
   The template sends the upstream OpenAI residency header (`us`). Set
   `openai.residency` to `null` to omit it.
4. Set `admin.default_password` only in the private host copy. Use at least 12 strong
   characters without `$`. Every start validates it, but only initial creation of
   `muxadmin` uses it. Change the password after first login. Editing the file
   does not reset the account.
5. Set both [Portainer stack Environment variables](portainer.env.example).
   Reuse the database password from step 2. One Redis password covers the server,
   health check and gateway. Keep passwords out of URLs. Restrict access to Portainer,
   Docker metadata and rendered Compose output, including Redis command arguments.

## Operations and recovery

Use a trusted route to `muxrelay:8080` on the default network. The UI is at `/` and
sign-in at `/login`. The image probes `/healthz` with a five-minute startup allowance.
Wait for `GET /readyz` to return 204 before routing traffic.

Redis disables AOF and automatic snapshots. A tmpfs mount keeps `/data` ephemeral.
Restarts reset sign-in sessions, cooldowns and affinity. Lost active leases may
cancel requests, and in-flight OAuth exchanges may require reauthorization.

The planned PostgreSQL 18 upgrade is separate. The reviewed image includes
`pg_dump` 18. If the database service is renamed, update both `muxrelay.depends_on`
and the default database URL. An optional `MUXRELAY_DATABASE_URL` override changes
the connection only. A stale dependency still fails Compose validation.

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
