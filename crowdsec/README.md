# CrowdSec gateway feed

`crowdsec/docker-compose.yml` runs the [CrowdSec Local API](https://docs.crowdsec.net/docs/configuration/crowdsec_configuration/) and [Blocklist Mirror](https://docs.crowdsec.net/u/bouncers/blocklist-mirror/). A gateway pulls a plain-text list of active IP and range bans. Neither container logs in to the gateway or creates firewall rules.

This is a **feed-only** stack. Local log acquisition is off. The server registers with the Central API for [community intelligence](https://docs.crowdsec.net/docs/central_api/community_blocklist/) with signal sharing off and additional subscriptions disabled. It needs outbound DNS and HTTPS. Community coverage depends on eligibility and available scenarios; an empty list is possible. Manual LAPI bans also appear. No reverse proxy, Docker socket or log mounts are required.

## Deployment inputs

Use a Git-backed Portainer or Arcane stack only after deployment approval. Before first start, copy these files from this directory to the Docker host. Create the parent directories first and preserve existing settings on upgrades.

| Source | Host path | Container path |
| --- | --- | --- |
| [CrowdSec overrides](config/config.yaml.local) | `/mnt/appdata/crowdsec/config/config.yaml.local` | `/etc/crowdsec/config.yaml.local` |
| [Mirror config](blocklist-mirror/crowdsec-blocklist-mirror.yaml) | `/mnt/appdata/crowdsec/blocklist-mirror/crowdsec-blocklist-mirror.yaml` | `/etc/crowdsec/bouncers/crowdsec-blocklist-mirror.yaml` (read-only) |

The CrowdSec image initializes the rest of `/etc/crowdsec` on first start. Do not replace `config.yaml` with the partial override. Check that **both** files exist: the directory mount alone does not enforce the presence of `config.yaml.local`, and omitting it can enable signal sharing. Leave `${API_KEY}` and `${FETCHER_IP}` literal in the Mirror file; Mirror expands them at runtime. A Git update does not copy files into appdata.

Set all three variables in the manager, not in Git:

| Variable | Required value |
| --- | --- |
| `CROWDSEC_MIRROR_KEY` | Dedicated random hex secret, generated once with `openssl rand -hex 32`. Keep it stable across redeploys. |
| `CROWDSEC_BIND_IP` | Private IPv4 address assigned to the Docker host on the trusted management network. Never use a wildcard or public address. |
| `CROWDSEC_FETCHER_IP` | Single IPv4 address of the actual gateway fetcher as seen by Mirror, without a CIDR suffix. Do not allow a shared proxy or NAT address. |

Only Mirror publishes TCP 41412. The endpoint is **HTTP**, not encrypted. Restrict the path to a trusted private network and limit ingress to the fetcher. Do not port-forward it. LAPI and metrics have no published ports. Use `docker compose -f crowdsec/docker-compose.yml config -q` with dummy inputs for static validation; rendered configuration contains secrets.

## Storage

Keep `/mnt/appdata/crowdsec/config` writable by the CrowdSec image and restricted to administrators. It persists registration and credentials. `crowdsec-data` is a local Docker volume for `/var/lib/crowdsec/data`, including SQLite and bouncer registrations. Keep the same project name and host; do not put SQLite on network storage. Mirror is stateless.

## Verify after approval

1. In the manager, check CrowdSec health and Mirror logs. In the CrowdSec console, check `cscli capi status`, `cscli bouncers list` (look for `mirror` polling), and `cscli decisions list -a`. Never paste secrets or raw decision lists into public reports.
2. From the allowed fetcher, verify `http://<private-host-ip>:41412/security/blocklist?ipv4only` returns HTTP 200 and one IPv4 address or CIDR per line when populated. A different source should get 403 or be blocked upstream. Use the exact URL: Mirror supports query overrides. The 10-second poll is Mirror to LAPI, not the gateway refresh interval.
3. **Before attaching any deny rule**, confirm the test address is absent, run `cscli decisions add --ip 192.0.2.123 --duration 2m --type ban` in the CrowdSec console, and verify the address appears and expires at the feed. Check that the gateway accepts the private URL, format, list size, refresh and removals. If it rejects private URLs, stop; do not make the feed public.
4. Any enforcement is a separate change. Use a dedicated external list, keep manual blocks independent, and check exemptions, rule order, empty lists and stale-feed behavior first. A gateway sees the CDN peer for proxied traffic, not the original visitor.

## Recovery

Detach or disable the consuming policy before withdrawing the feed: a gateway may cache old entries. Back up and restore the config and data volume together with the stack stopped through its manager. Revert the Git revision and matching manager inputs as needed. The image registers a new bouncer name only once; changing the environment alone does not rotate its stored key. For planned rotation, stop Mirror, revoke only `mirror` with `cscli bouncers delete mirror`, update the shared secret and redeploy both services through the manager. Verify fresh polls before reattaching a policy. Never delete volumes to fix authentication.
