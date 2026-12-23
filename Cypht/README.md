# Cypht

Webmail aggregator using `cypht/cypht:latest` and the owner-selected `mariadb:10`.
This simplified recipe is for a fresh installation, not an existing-database
migration. Mail stays on the configured providers; Cypht is not a mail server.

## Before deployment

Deploy from Git through Portainer using `Cypht/docker-compose.yml`; supply stack
variables in Portainer's Environment editor. A local `.env` or shell environment
is not automatically passed to Portainer. Use [`.env.example`](.env.example) as the
variable checklist and keep actual values private.

- MariaDB stores data in the project-scoped local `cypht-db` volume at
  `/var/lib/mysql`. Its port is not published. The DB credentials are literal
  Compose settings; `DB_PASSWORD` and `DB_ROOT_PASSWORD` are not wired overrides.
- Cypht publishes HTTP port 80 on host `HTTP_PORT`, default **58090**, using the
  normal host bind. There is no `BIND_IP` option in this recipe.
- The current Compose file includes an attachment staging bind to
  `/var/lib/hm3/attachments`. `ATTACHMENT_DIR` selects its host source; unset or
  empty uses the existing Compose path fallback and does not remove the bind.
  Ensure that dedicated directory permits the image's ownership changes and writes.
- The owner supplies the initial Cypht login, not a mailbox password. A blank or
  unset `AUTH_USERNAME` uses the Compose default. Set `AUTH_PASSWORD` or, if it
  is blank or unset, `DF_PASSWORD`. Compose requires a nonempty value on every
  deployment, including redeploys, because it cannot inspect the database.
- The [startup script](https://github.com/cypht-org/cypht/blob/v2.15.0/scripts/setup_system.sh)
  passes both login fields as unquoted shell arguments. Avoid whitespace and
  glob characters (`*`, `?`, `[`). Startup skips an existing username without
  resetting its password; a new username can create another account.

The stock image's Nginx configuration is used. `DB_DATA_DIR` and
`NGINX_CONFIG_PATH` are obsolete options, and the tracked `nginx.conf` is not mounted.

## Valkey cache

Cypht uses `valkey/valkey:latest` for disposable IMAP and feed cache entries.
Authentication, settings and sessions stay in MariaDB. Cypht's [Redis client](https://github.com/cypht-org/cypht/blob/v2.15.0/lib/cache.php#L230-L265)
prefers a Unix socket, so `REDIS_SOCKET` is explicitly empty to use `valkey` on
TCP port `6379`. Only Cypht and Valkey share the internal cache network. The
cache has no password or published port; keep it private.

Snapshots and append-only logging are off. Valkey evicts least recently used
keys at a `128mb` memory target, not a hard limit on container memory. A restart
clears the cache. Cypht does not wait for Valkey: if the initial connection
fails, it [continues without caching](https://github.com/cypht-org/cypht/blob/v2.15.0/lib/cache.php#L418-L463).
Cold or unavailable caches can increase requests to mail and feed servers.

## Self-hosted mail (optional)

Since [v2.15.0](https://github.com/cypht-org/cypht/releases/tag/v2.15.0), Cypht
blocks private and loopback addresses by default for new and saved IMAP, SMTP,
JMAP, EWS and Sieve servers. Check DNS from the container's perspective: even a
public hostname can resolve privately. [Every resolved address](https://github.com/cypht-org/cypht/blob/v2.15.0/modules/core/hm-server-target.php#L253-L323)
must be allowed. Unresolved names and link-local addresses remain blocked.

Leave `ALLOW_INTERNAL_SERVERS` unset or `false` for public servers. Only on a
trusted single-user instance that needs private mail access, set it to `true` in
Portainer's stack Environment. This relaxes SSRF protection for the whole instance,
not just one mailbox. It does not configure DNS or routing.

Separately, v2.15.0 verifies TLS certificates for IMAP, SMTP and autodiscovery,
including saved accounts. Use a matching hostname and a certificate trusted by
the container. The internal-server option does not bypass TLS checks. Leave
**Accept an invalid certificate** off: it disables certificate and hostname
verification for that server.

## Remote HTTPS

Terminate TLS at a trusted reverse proxy. Redirect HTTP to HTTPS and forward
requests to the published `HTTP_PORT` over HTTP. Limit backend access to the proxy.

- Preserve the browser-facing `Host`, `Origin` and `Referer`. Strip incoming
  `X-Forwarded-Host` or overwrite it with the public host. Cypht prefers its first
  value over `Host` for [origin checks](https://github.com/cypht-org/cypht/blob/v2.15.0/lib/module.php#L216-L320)
  and cookie scope. A mismatch can end the session. Keep origin checks enabled.
- With stock Nginx and an HTTP backend, `X-Forwarded-Proto` alone does not set
  Cypht's [TLS flag](https://github.com/cypht-org/cypht/blob/v2.15.0/lib/request.php#L195-L201).
  Verify that the proxy marks session cookies `Secure` and that login survives
  navigation and reload over HTTPS. A healthy container does not test sign-in.

## Status and data safety

On 2026-12-22, `cypht/cypht:latest` and `2.15.0` shared the same image digest.
The [release example](https://github.com/cypht-org/cypht/blob/v2.15.0/docker/docker-compose.yaml)
also pairs `mariadb:10` with the `mysql` driver. All three image tags can move.
This combination has been checked statically, not tested end to end.

Keep the DB volume when recreating the stack. Once accounts exist, retain encrypted
off-host logical DB backups and the matching Cypht login secret versions needed to
read saved settings. Test recovery on an isolated disposable database, never against
production mailboxes. Attachment staging is temporary working data, not a mailbox
backup.
