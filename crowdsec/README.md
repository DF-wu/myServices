# CrowdSec gateway feed

`crowdsec/docker-compose.yml` runs the [CrowdSec Local API](https://docs.crowdsec.net/docs/configuration/crowdsec_configuration/) and [Blocklist Mirror](https://docs.crowdsec.net/u/bouncers/blocklist-mirror/). Compatible consumers can pull a plain-text list of active IP and range bans. A separate [UniFi bouncer](https://github.com/developingchet/cs-unifi-bouncer-pro) manages inbound IPv4 bans over the controller API. It does not depend on the gateway fetching the Mirror URL. Controller writes are disabled by default.

Local detection runs in **simulation mode** on Nginx Proxy Manager (NPM), SSH and UniFi events. The server registers with the Central API for [community intelligence](https://docs.crowdsec.net/docs/central_api/community_blocklist/) with signal sharing off and additional subscriptions disabled. It needs outbound DNS and HTTPS. Community coverage depends on eligibility and available scenarios; an empty list is possible. Manual LAPI bans also appear. No Docker socket or changes to NPM are required.

## Operating policy and follow-up

**2026-12-21 review:** Community ingestion, gateway synchronization and exclusions were verified by comparing active decisions and direct feeds with controller list membership. This checks configuration, not packet-level enforcement. SSH login and NPM access parsing were verified; error-log coverage and client attribution remain open. A sample CEF parse is not a live syslog test.

The [bouncer rollout](https://github.com/DF-wu/myServices/commit/1de512e5ae98917f7472c68b6436cfd622e1d579) separates **what the gateway enforces** from **what the engine observes**. The repository defaults to dry run. An approved live profile sets `CROWDSEC_UNIFI_DRY_RUN=false` and `CROWDSEC_UNIFI_ORIGINS=CAPI` privately, with [Spamhaus DROP](https://www.spamhaus.org/blocklists/do-not-route-or-peer/) as a direct feed. Keep NPM and SSH in simulation and leave internal gateway logging selected. A running relay is not evidence of live gateway logs. Mirror is optional for other consumers; it is not in the UniFi enforcement path.

| Next check | Completion criterion |
| --- | --- |
| Protect legitimate traffic | Refresh the private exclusions when WAN, trusted administration sources, server addresses or CDN ranges change. Check current **and announced** ranges against both feeds, including covering CIDRs. Require zero protected overlap in the resulting gateway lists. Never create broad allow policies to compensate. |
| Audit automatic updates | After feed changes, shard creation or image upgrades, check `status sync` for no dirty shards or unsynced IPs. Compare effective membership and policy order with active, unexpired IPv4 bans and direct feeds after exclusions. Preserve manual lists. An empty update is not an empty active list. |
| Establish HTTP attribution | Access logs can parse successfully while identifying the CDN rather than the visitor. Trust only verified origin peers; test [Cloudflare](https://developers.cloudflare.com/fundamentals/reference/http-headers/#cf-connecting-ip) and [EdgeOne](https://edgeone.ai/document/54211) separately, plus direct requests with forged headers. A gateway cannot block a visitor hidden behind a CDN. Use edge or proxy enforcement for those clients. |
| Resolve parser gaps | Check active access **and** error files separately. Reproduce unparsed error formats with sanitized fixtures and `cscli explain`. Recheck after log rotation. Do not assume all server errors or SSH session messages are attack events. |
| Assess local enforcement | Review simulated alerts and shared-source false positives. Verify failed SSH login bursts and account enumeration separately from successful sessions. Consider narrowly scoped SSH scenarios first. Changing simulation alone does not change the CAPI-only origin filter. Require separate approval for each expansion, test expiry and verify recovery access. |
| Evaluate optional feeds | [Console enrollment](https://docs.crowdsec.net/docs/cscli/cscli_console_enroll/) does not enable [additional subscriptions](https://docs.crowdsec.net/u/console/blocklists/subscription/). Before opting in, check freshness, licensing, overlap and source attribution. Subscription pulls, signal sharing and enforcement require independent decisions. Do not put CTI credentials in Compose or feed URLs. |

Keep approval and validation records private. A manager Git sync does not update host-side files, refresh static exclusions or guarantee an image-only refresh. Apply host configuration changes separately and verify the effective settings after redeployment. For headless operation, use the deployment manager for container logs, `cscli` for local state, and the gateway for actual policy membership. [CrowdSec Console](https://app.crowdsec.net/) will not show every local simulation or direct feed.

For gateway logs, keep the receiver ready without changing the logging destination. If external retention is required, first verify whether the controller offers a second destination. Where the SIEM option replaces internal storage, assess event notifications instead or obtain approval for a retention and rollback plan before switching.

## NPMplus log handoff

**Blocked:** follow the [NPMplus migration plan](../TODO/NPM_migration/NPMPLUS_MIGRATION_PLAN.md) before replacing the current NPM reader. This is a future cutover checklist, not an instruction to change the running stack.

1. Recheck the [log format change](https://github.com/ZoeyVid/NPMplus/releases/tag/2026-12-19-r1) and the candidate's [collection instructions](https://github.com/ZoeyVid/NPMplus/tree/2026-12-19-r1#crowdsec). On the isolated copy, enable `LOGROTATE`, use a compatible `ZoeyVid/npmplus` collection and label its separate input `type: npmplus`. Do not feed new logs to the existing `nginx-proxy-manager` parser.
2. Map only the new log directory read-only. Preserve query redaction and test it against the new format. Verify source IP, status, path, parser counters and rotation with sanitized samples. Keep the original reader for any remaining NPM instances. Never ingest the same events twice.
3. Treat inline bouncer and AppSec activation as separate projects. Review private LAPI reachability, host networking assumptions and separate credentials. AppSec forces request buffering; test upload limits and streaming per route before enabling it. On rollback restore the prior log path, acquisition file and collection together.

## Deployment inputs

Use a Git-backed Portainer or Arcane stack only after deployment approval. Before first start, copy these files from this directory to the Docker host. Create the parent directories first and preserve existing settings on upgrades.

| Source | Host path | Container path |
| --- | --- | --- |
| [CrowdSec overrides](config/config.yaml.local) | `/mnt/appdata/crowdsec/config/config.yaml.local` | `/etc/crowdsec/config.yaml.local` |
| [Mirror config](blocklist-mirror/crowdsec-blocklist-mirror.yaml) | `/mnt/appdata/crowdsec/blocklist-mirror/crowdsec-blocklist-mirror.yaml` | `/etc/crowdsec/bouncers/crowdsec-blocklist-mirror.yaml` (read-only) |
| [NPM acquisition](config/acquis.d/npm.yaml) | `/mnt/appdata/crowdsec/config/acquis.d/npm.yaml` | `/etc/crowdsec/acquis.d/npm.yaml` |
| [Global simulation](config/simulation.yaml.local) | `/mnt/appdata/crowdsec/config/simulation.yaml.local` | `/etc/crowdsec/simulation.yaml.local` |
| [Syslog inputs](config/acquis.d/syslog.yaml) | `/mnt/appdata/crowdsec/config/acquis.d/syslog.yaml` | `/etc/crowdsec/acquis.d/syslog.yaml` |
| [UniFi relay](rsyslog/rsyslog.conf) | `/mnt/appdata/crowdsec/rsyslog/rsyslog.conf` | `/etc/rsyslog.conf` (relay, read-only) |

The CrowdSec image initializes the rest of `/etc/crowdsec` on first start. Do not replace `config.yaml` with the partial override. Check that **all six** files exist: the directory mount alone does not enforce the presence of `config.yaml.local`, and omitting it can enable signal sharing. Leave `${API_KEY}` and `${FETCHER_IP}` literal in the Mirror file; Mirror expands them at runtime. A Git update does not copy files into appdata.

Stage the simulation override **before** starting the log agent. It puts all local scenarios in observation mode; it does not disable manual or Central API decisions. This is independent of the UniFi enforcement setting. The [official NPM collection](https://github.com/crowdsecurity/hub/blob/master/collections/crowdsecurity/nginx-proxy-manager.md) tails active proxy-host logs only, not rotated archives. File and discovery polling support network shares. Query stripping trades some query-based detection for less sensitive data in events. It does not sanitize original logs, URL paths or arbitrary error text. Keep logs private and check the actual client address behind each CDN before enabling any remediation.

Set these variables in the manager, not in Git:

| Variable | Required value |
| --- | --- |
| `CROWDSEC_NPM_LOG_DIR` | Existing absolute path to the NPM logs directory, mounted read-only. Do not mount the entire NPM data tree. |
| `CROWDSEC_MIRROR_KEY` | Dedicated random hex secret, generated once with `openssl rand -hex 32`. Keep it stable across redeploys. |
| `CROWDSEC_BIND_IP` | Private IPv4 address assigned to the Docker host on the trusted management network. Never use a wildcard or public address. |
| `CROWDSEC_FETCHER_IP` | Single IPv4 address of the actual gateway fetcher as seen by Mirror, without a CIDR suffix. Do not allow a shared proxy or NAT address. |

Mirror publishes TCP 41412. The endpoint is **HTTP**, not encrypted. Restrict the path to a trusted private network and limit ingress to the fetcher. Do not port-forward it. LAPI and metrics have no published ports. Use `docker compose -f crowdsec/docker-compose.yml config -q` with dummy inputs for static validation; rendered configuration contains secrets.

## SSH and UniFi log inputs

The optional [user unit](systemd/crowdsec-sshd.service) forwards only new `sshd.service` messages to `127.0.0.1:1514/udp`. Use a persistent user manager with permission to read that journal, `journalctl` and util-linux `logger`. Verify the unit name on the host first. Install under `~/.config/systemd/user/`, run `systemctl --user daemon-reload` and `systemctl --user enable --now crowdsec-sshd.service`. Verify an ordinary SSH login advances acquisition metrics. Stop it with `systemctl --user disable --now crowdsec-sshd.service` before removing the receiver. No journal directory, SSH keys or Docker socket are mounted.

The [UniFi collection](https://github.com/crowdsecurity/hub/blob/master/collections/crowdsecurity/unifi.md) receives CEF and plain device logs separately via a small rsyslog relay. Make the relay config readable by the image's non-root user. It accepts only `CROWDSEC_UNIFI_IP` on private UDP 5514; restrict ingress on a trusted management network. UDP is unauthenticated and can drop records. Leave ports 5515 and 5516 internal. This stack does not switch the console's logging destination. Check the impact on internal retention before selecting a remote SIEM. Prefer security detections and admin activity to full traffic capture. Verify real events separately from test packets. Restart the relay through the manager if the engine's container IP changes and forwarding stops.

## UniFi enforcement

The [bouncer configuration](https://github.com/developingchet/cs-unifi-bouncer-pro/blob/v2.5.0/docs/CONFIGURATION.md) uses environment variables. Before syncing, stage a verified public CA or trusted console certificate at `/mnt/appdata/crowdsec/unifi-bouncer/certs/unifi.pem`. The non-root process must be able to read it. Do not mount a private key. Verify the hostname and trust chain again after certificate rotation.

| Additional manager variable | Value |
| --- | --- |
| `CROWDSEC_UNIFI_HOST` | Bare DNS name matching the console certificate, without scheme or port. |
| `CROWDSEC_UNIFI_IP` | Console IPv4 address for the container-local hostname mapping. |
| `CROWDSEC_UNIFI_API_KEY` | Dedicated UniFi Network integration key with the least access needed to read the default site, lists, zones and policies in preview. Live operation also requires permission to manage the dedicated lists and block policies. |
| `CROWDSEC_UNIFI_LAPI_KEY` | A separate key from `cscli bouncers add unifi` in the CrowdSec console. Store the one-time output privately. Do not reuse the Mirror key. |
| `CROWDSEC_UNIFI_WHITELIST` | Required protected addresses and CIDRs, comma-separated. Include WAN, management, trusted servers and current CDN origin ranges. Refresh on address changes; an overlapping feed range is skipped in full. |
| `CROWDSEC_UNIFI_DRY_RUN` | Defaults to `true`. Only `false` is intended for approved enforcement. |
| `CROWDSEC_UNIFI_ORIGINS` | Defaults to `CAPI` (community only). The origin filter applies to LAPI decisions, not direct feeds. Do not use an unfiltered stream. |
| `CROWDSEC_UNIFI_FEEDS` | Optional comma-separated HTTPS URLs for plain-text IP/CIDR lists, e.g. [Spamhaus DROP](https://www.spamhaus.org/blocklists/do-not-route-or-peer/). Review provider terms and range coverage. |

The bouncer polls the private LAPI every 30 seconds. It downloads optional feeds directly every 24 hours and previews their counts in dry run. Those feeds do **not** populate CrowdSec decisions or Mirror. No bouncer ports are published. The image supplies its own health check; keep `unifi-data` local for the bbolt state, separate from CrowdSec SQLite.

Before switching from preview to live, back up controller policy and list state, check exclusions and confirm an independent administration path. Verify `External->Internal`, IPv4 only, `NEW,INVALID`, no egress pairs and no name collisions. Test a restricted first batch. Live mode owns its lists (up to 8,000 IPv4 entries each) and matching block policies, including cleanup. Check membership, protected ranges and priority relative to allow rules after rollout. Do not edit managed lists by hand. Never reuse manual object names or descriptions. A change of origin filter does not revoke stored claims.

For rollback, stop the writer through the manager, disable only its owned policies in the controller and compare against the backup. Switching to dry run alone does not remove existing policies. Preserve state and review `drain --dry-run` before any cleanup. The bouncer is headless: use `status sync` in the container and inspect policies and lists in UniFi Network.

## Storage

Keep `/mnt/appdata/crowdsec/config` writable by the CrowdSec image and restricted to administrators. It persists registration and credentials. `crowdsec-data` is a local Docker volume for `/var/lib/crowdsec/data`, including SQLite and bouncer registrations. Keep the same project name and host; do not put SQLite on network storage. Mirror is stateless.

## Verify after approval

Check `cscli simulation status`, `cscli collections list` and `cscli metrics show acquisition` in the CrowdSec console. Expect global simulation enabled, the NPM collection installed and counters increasing as new requests arrive. Check proxy attribution and parsing errors; do not treat the presence of alerts as authorization to block. To roll back ingestion, restore the preceding feed-only Compose through the manager and keep the existing data volumes and settings.

1. In the manager, check CrowdSec health and Mirror logs. In the CrowdSec console, check `cscli capi status`, `cscli bouncers list` (look for `mirror` polling), and `cscli decisions list -a`. Never paste secrets or raw decision lists into public reports.
2. From the allowed fetcher, verify `http://<private-host-ip>:41412/security/blocklist?ipv4only` returns HTTP 200 and one IPv4 address or CIDR per line when populated. A different source should get 403 or be blocked upstream. Use the exact URL: Mirror supports query overrides. The 10-second poll is Mirror to LAPI, not the gateway refresh interval.
3. **Before attaching any deny rule**, confirm the test address is absent, run `cscli decisions add --ip 192.0.2.123 --duration 2m --type ban` in the CrowdSec console, and verify the address appears and expires at the feed. Check that the gateway accepts the private URL, format, list size, refresh and removals. If it rejects private URLs, stop; do not make the feed public.
4. Any enforcement is a separate change. Use a dedicated external list, keep manual blocks independent, and check exemptions, rule order, empty lists and stale-feed behavior first. A gateway sees the CDN peer for proxied traffic, not the original visitor.

## Recovery

Detach or disable the consuming policy before withdrawing the feed: a gateway may cache old entries. Back up and restore the config and both data volumes together with the stack stopped through its manager. Revert the Git revision and matching manager inputs as needed. The image registers a new bouncer name only once; changing the environment alone does not rotate its stored key. For planned rotation, stop Mirror, revoke only `mirror` with `cscli bouncers delete mirror`, update the shared secret and redeploy both services through the manager. Verify fresh polls before reattaching a policy. Never delete volumes to fix authentication.
