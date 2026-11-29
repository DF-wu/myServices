# Native Discord mirror runbook

Return to the [ChatStack Lilac guide](README.md) for provider mapping, configuration
ownership and release/backup procedure. This runbook describes the current
[Compose recipe](../docker-compose.yml), including the known Catalina duplicate.

## Current Compose behavior

Core reads the standard container variable `LILAC_NATIVE_DISCORD_WEBHOOK_URL`.
Store actual webhook URLs only in protected Portainer stack Environment. Use an
owner-provisioned incoming webhook for an ordinary Discord text channel.

| Service | Active recipe entries | Effective behavior today |
| --- | --- | --- |
| `lilac-catalina` | Earlier instance-specific expression, then duplicate generic mapping | **Last entry wins:** runtime value comes from `LILAC_NATIVE_DISCORD_WEBHOOK_URL`; Catalina's instance input does not currently override it |
| `lilac-claudia` | Single mapping from `LILAC_CLAUDIA_NATIVE_DISCORD_WEBHOOK_URL` | Unset or empty disables its mirror; no generic fallback |

Catalina's earlier active expression is:

```text
LILAC_NATIVE_DISCORD_WEBHOOK_URL=${LILAC_CATALINA_NATIVE_DISCORD_WEBHOOK_URL-${LILAC_NATIVE_DISCORD_WEBHOOK_URL:-}}
```

The later active entry is:

```text
LILAC_NATIVE_DISCORD_WEBHOOK_URL=${LILAC_NATIVE_DISCORD_WEBHOOK_URL}
```

Synthetic Compose rendering confirms the later entry wins, including when the
instance input is explicitly empty. If the generic input is unset/empty, Catalina's
effective mirror is off even when its instance input has a value. Do not rely on
an instance-specific Catalina override or empty disable override until corrected.
Both entries remain active in this documentation refresh, preserving runtime behavior.

## Separately authorized correction

In a separate behavior-changing recipe update, remove only the **later generic
duplicate** and retain the earlier instance-specific expression and fallback.
Render unset, empty and distinct inputs before approval: an unset Catalina input
falls back to the generic value, an explicitly empty input disables mirroring,
and a nonempty input selects its own destination. Claudia must retain its single
instance-only mapping and remain off when unset. Review Portainer Environment
privately before merge; the correction can change Catalina's destination or activate
recording on the next authorized recreation.

## Activation and verification

Check the Git-backed stack's configured update policy before any merge; do not
assume a fixed polling interval. Changed Environment values require recreation
of the affected container through Portainer under owner authorization. A plain
restart does not refresh Compose environment values. No new webhook, activation,
restart or duplicate correction is performed by this documentation PR.

Core activates recording on startup for a valid runtime webhook; unset/empty disables
it. The mirror records eligible new native user-visible text and ready attachments,
not internal logs, reasoning, tool events or Discord history. It is best-effort,
with no history backfill, durable outbox or restart replay. Optional
`LILAC_NATIVE_DISCORD_ROUTING=threaded` persists child-thread routing identities in
`native-surface.db`, but does not make message delivery durable. The recipe forwards
that routing input to Catalina only; this guide adds no Claudia mapping.

During an authorized test, verify a new native message reaches only the intended
destination and the other instance remains isolated. Do not expose webhook URLs,
message contents or private IDs in reports. For uncertain child creation, use the
fork's targeted reconciliation procedure; never delete all routing records. See the
[fork mirror reference](https://github.com/DF-wu/catalina-mono/blob/main/docs/native-discord-mirror.md)
for delivery limits, edit/delete behavior and recovery guarantees.
