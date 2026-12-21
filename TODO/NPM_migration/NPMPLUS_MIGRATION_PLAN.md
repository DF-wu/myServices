# Official Nginx Proxy Manager to NPMplus

**On hold — 2026-12-21.** Keep `jc21/nginx-proxy-manager` in service. Only the compatibility preflight is complete. No NPMplus conversion, traffic switch or inline WAF rollout is authorized by this plan.

This is a separate migration from the [historical jlesage-to-jc21 plan](NPM_MIGRATION_PLAN.md). The [legacy recipe](../../NginxProxyManager/docker-compose.yml) uses `/config`; the [official recipe](../../_FORMAL/NginxProxyManager/docker-compose.yaml) uses `/data` and `/etc/letsencrypt`. Start from the actual upstream NPM data and its deployment manager, not the old conversion script, staging tree or example image tag.

## Why the stable upgrade is blocked

NPM 2.17.1 records the [user permission metadata migration](https://github.com/NginxProxyManager/nginx-proxy-manager/blob/v2.17.1/backend/migrations/20260906220000_user_permission_meta.js) in SQLite. Of 20 applied migration names checked, `20260906220000_user_permission_meta.js` was the only one absent from both stable targets below. A target that cannot reconcile the recorded history can fail before it starts serving requests.

| Target checked | Result | Decision |
| --- | --- | --- |
| [2026-12-09-r2](https://github.com/ZoeyVid/NPMplus/tree/2026-12-09-r2/backend/migrations) | Missing the file | Do not migrate via this catalog build. |
| [2026-12-19-r1](https://github.com/ZoeyVid/NPMplus/tree/2026-12-19-r1/backend/migrations) | Missing the file | Latest stable at review time; still blocked. |
| [Development snapshot](https://github.com/ZoeyVid/NPMplus/blob/6e741a839b9663fb2c92885f4949342067820bbf/backend/migrations/20260906220000_user_permission_meta.js) | File present | Evidence of upstream progress, not production readiness. |

The maintainer [confirmed the issue in #4207](https://github.com/ZoeyVid/NPMplus/issues/4207). Its closure reflects the development fix, not a verified stable release. Do not delete migration records, fabricate a missing file, downgrade NPM or point a development image at production data.

## Resume criteria

- [ ] Check the [latest full release](https://github.com/ZoeyVid/NPMplus/releases/latest) and the actual version offered by each deployment manager. A catalog can lag upstream. Record the resolved artifact privately and repeat the check if it changes.
- [ ] Compare **all** names from `SELECT name FROM migrations ORDER BY id;` on a read-only SQLite snapshot with `backend/migrations/` in that release. Confirm the permission migration is present or an upstream compatibility path is documented. A matching filename alone is not a pass.
- [ ] Review [upstream compatibility and migration instructions](https://github.com/ZoeyVid/NPMplus/tree/2026-12-19-r1#compatibility-to-upstream) against the candidate. Verify CPU support, SQLite, DNS challenge provider, certificate storage, private HTTPS admin access and required port protocols. Obtain approval for a rehearsal before starting anything.

## Rehearse on a disposable copy

1. Pick the smallest, least disruptive proxy first. Keep TrueNAS Apps in charge of its apps and Portainer in charge of its Git stacks. Do not repurpose a manager checkout as persistent storage. Inventory the effective mounts, listeners, certificates, roles, routes and custom directives privately.
2. Take a consistent snapshot of SQLite, `/data`, `/etc/letsencrypt`, custom configuration and manager settings. Account for WAL, symlinks, ownership, permissions and nested mounts. Restore and verify an independent **original NPM** copy before conversion. Keep the originals and the rollback copy untouched.
3. Give NPMplus a separate writable clone and isolated listeners. Prevent public traffic, production upstream side effects, DNS writes and ACME renewals. No mount or symlink may lead back to live storage. Follow the [migration sequence](https://github.com/ZoeyVid/NPMplus/tree/2026-12-19-r1#migration-from-upstreamvanilla-nginx-proxy-manager): verify certificate import into `/data` before removing the temporary `/etc/letsencrypt` mount from the clone and redeploying it.
4. Start from NPMplus templates. Port only intentional overrides, including long proxy timeouts where required. Do not replace the new global `nginx.conf` with the old one. Update admin proxy upstreams and health checks for **HTTPS** without widening management access.

### Acceptance checklist

- [ ] Database conversion and subsequent restart succeed. Compare user roles, least-privilege access, ACL denial cases, disabled hosts, redirects, dead hosts, custom locations and path rewriting against the baseline.
- [ ] Validate Nginx configuration, SNI, certificate chains and the renewal method. A valid imported certificate does not prove renewal. Use an approved staging challenge separately; never run two active renewers.
- [ ] Exercise WebSockets, SSE/time-to-first-token, long requests, large uploads and downloads. Compare intended TCP/UDP streams and listener exposure. Do not publish an inactive stream or enable HTTP/3 merely because the new template offers it.
- [ ] For each CDN and direct path, compare the actual peer and restored client IP. Reject forwarded headers from untrusted peers. Verify private and public routes independently.
- [ ] Verify the [CrowdSec handoff](../../crowdsec/README.md#npmplus-log-handoff). Confirm new log lines are parsed after rotation, with no double ingestion or new enforcement.

## Cutover and rollback

After a successful rehearsal, request a separate maintenance window and cutover approval. Freeze writes, refresh the backup, stop the old proxy through its manager and convert a fresh clone using the tested release. Reuse approved listeners where possible. Do not bundle DNS, gateway, WAF or deployment ownership changes. Check internal and external traffic before repeating on a larger deployment.

**Roll back** on startup failure, permission drift, broken TLS, failed critical routes or lost client attribution. Stop NPMplus, return the listeners and log reader to the original NPM instance and its original storage, then recheck login, TLS, routing and CrowdSec counters. Never run upstream NPM on a converted database. Retain the rollback set until acceptance and renewal checks pass.
