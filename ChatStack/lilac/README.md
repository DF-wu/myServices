# ChatStack Lilac: Catalina and Claudia

This guide covers `lilac-catalina` and `lilac-claudia` in the
[ChatStack recipe](../docker-compose.yml). The fork is now called
[Catalina Mono](https://github.com/DF-wu/catalina-mono); its public images retain
`ghcr.io/df-wu/lilac-mono:catalina` and `ghcr.io/df-wu/lilac-mono:claudia`.
Preserve these required instance variants. The normal official `latest` policy
is not a reason to replace them with another variant or an image override.

- [Configuration and v3 migration](#configuration-and-v3-migration)
- [Portainer inputs and credential ownership](#portainer-inputs-and-credential-ownership)
- [Model routes and discovery](#model-routes-and-discovery)
- [Upgrade, verification and rollback](#upgrade-verification-and-rollback)
- [Native Discord mirror runbook](discord-mirror.md), including the Catalina duplicate
- [Synthetic stock v3 starter](../core-config.example.yaml)

## Configuration and v3 migration

Each instance persists its own `DATA_DIR/core-config.yaml` and `native-surface.db`
under its existing `/data` mount. Keep configuration, authentication, history and
native deployment records separate. Compose neither mounts the sample nor supplies
a Lilac `env_file` or initialization service. Committing the sample does not update
running instances; do not add a bootstrap mount or change data paths to do so.

Adapt a private copy of the stock v3 starter to the installed build, authorized
endpoint, model IDs and surface settings. It deliberately uses synthetic values
and leaves Native access and delegation disabled. It is not a replacement for an
existing instance's complete configuration.

`configVersion` is manual: omission means **v1**, and a binary upgrade does not
rewrite v1/v2 files to v3. The old repository sample omitted the version and used
legacy top-level `providers`, model maps and `system_prompt` that did not configure
the current runtime as intended. Do not migrate by changing the version alone.
Follow the [upstream migration guide](https://github.com/stanley2058/lilac-mono/blob/main/docs/core-config-migrations.md)
and the [fork's retained settings](https://github.com/DF-wu/catalina-mono/blob/main/docs/core-config-migrations.md#retained-fork-settings-in-v2-and-v3).

Before adopting v3, move old subagent profile authority to
`agent.subagents.permissions`, choose models separately, and remove rejected fields
and retired tool names. V3 defaults an unspecified delegation profile to **full**
when the caller may grant it, otherwise the caller's own profile; v1/v2 default
to restricted. `full` normally grants globally enabled tools/callables, network,
workspace writes, native Bash and further delegation. Review resolved permissions,
MCP `allowSubagents`, and execution authority. A read-oriented tool profile with
native Bash is not an OS filesystem sandbox.

Customized native deployment settings formerly stored in YAML need a v2 startup
to import them before removal and conversion to v3. Check Settings > Deployment;
an existing database record takes precedence. Configuration version, native wire
protocol and database schema versions are independent compatibility checks.
Use the installed build's generated `DATA_DIR/.schemas/core-config.schema.json`
for editor validation. Supported edits, including named endpoint URLs, hot reload.
Restart-only fields such as `surface.native.port` still need a separately authorized
update. Preserve existing ports, origins, proxy and surface settings.

## Portainer inputs and credential ownership

For Git-backed Portainer stacks, Git is the recipe authority and stack **Environment**
supplies Compose interpolation inputs. A shell export or checkout `.env` is not
evidence that Portainer passes a value to Core. Keep credentials in the protected
deployment workflow, never in the sample, PR, logs or command output.

| Portainer stack input | Catalina container environment | Claudia container environment | Consumer |
| --- | --- | --- | --- |
| `OPENAI_BASE_URL` | `OPENAI_BASE_URL` | `OPENAI_BASE_URL` | OpenAI Responses provider |
| `OPENAI_API_KEY_CATALINA` / `OPENAI_API_KEY_CLAUDIA` | `OPENAI_API_KEY` from Catalina input | `OPENAI_API_KEY` from Claudia input | OpenAI credentials |
| `OPENAI_COMPATIBLE_BASE_URL` | `OPENAI_COMPATIBLE_BASE_URL` and `ANTHROPIC_BASE_URL` | Same names | Legacy compatible consumers and Anthropic base prefix |
| `OPENAI_COMPATIBLE_API_KEY_CATALINA` / `OPENAI_COMPATIBLE_API_KEY_CLAUDIA` | `OPENAI_COMPATIBLE_API_KEY` and `ANTHROPIC_API_KEY` from Catalina input | Same names from Claudia input | Compatible credentials and existing Anthropic wiring |
| `SMART_SEARCH_OPENAI_COMPATIBLE_API_URL` | `OPENAI_COMPATIBLE_API_URL` | `OPENAI_COMPATIBLE_API_URL` | Smart Search endpoint, independent of Core model routing |
| `DISCORD_TOKEN` / `DISCORD_TOKEN_CLAUDIA` | `DISCORD_TOKEN` from generic input | `DISCORD_TOKEN` from Claudia input | Discord bot ingress |
| `LILAC_NATIVE_LOCAL_USERNAME`, `LILAC_NATIVE_LOCAL_PASSWORD_HASH` | Same names | Same names | Existing local Native authentication |
| `LILAC_NATIVE_SESSION_SECRET` / `LILAC_NATIVE_SESSION_SECRET_CLAUDIA` | `LILAC_NATIVE_SESSION_SECRET` from generic input | Same name from Claudia input | Native session signing |

See the [Discord runbook](discord-mirror.md#current-compose-behavior) for webhook
inputs and Catalina's duplicate; do not infer them from the provider table.
Other service mappings, dependencies and integrations remain as defined in the
recipe. This table is not a private deployment inventory.

A named server's `apiKeyEnv: OPENAI_COMPATIBLE_API_KEY` looks up the **container**
variable, not a literal key or the Portainer `_CATALINA`/`_CLAUDIA` input.
The existing Anthropic mapping intentionally reuses the compatible base and key.
It works only if that endpoint accepts Anthropic Messages at the same API prefix;
do not append `/messages` or assume compatible chat implies Anthropic support.

Changed Environment values need container **recreation through Portainer** to
reach Core. A plain restart reuses the container's configured environment. Config
reload alone cannot rotate a process environment key. Coordinate changes with the
owner and limit updates to the authorized instance, not the whole shared stack.

Native browser dictation is separate: Settings > Settings > Dictation stores the
complete transcription URL and model per browser installation/account. The optional
ASR token stays only in the current tab's memory. Audio goes directly from the
browser to ASR, not through Core's compatible/OpenAI routes. Preserve these browser
settings separately; changing model provider URLs does not configure ASR. See
[native dictation](https://github.com/DF-wu/catalina-mono/blob/main/docs/native-surface.md#microphone-dictation).

## Model routes and discovery

The [starter](../core-config.example.yaml) defines a named `gateway` under
`models.providers.openaiCompatible`. Settings have distinct purposes:

| Reference or setting | Resolution |
| --- | --- |
| `models.def.assistant` | Alias targeting one canonical provider/model; alias names cannot contain `/` |
| `models.main.model: assistant` | Main slot selects the alias; `fast` is a separate slot |
| `openai-compatible/gateway/example-chat-model` | Named server; sends `example-chat-model` to its YAML `baseUrl`, using the variable named by `apiKeyEnv` |
| `openai-compatible/example-chat-model` | Legacy direct ID uses `OPENAI_COMPATIBLE_BASE_URL` and `OPENAI_COMPATIBLE_API_KEY` |
| `openai/<model>` | OpenAI Responses uses `OPENAI_BASE_URL` and `OPENAI_API_KEY` |

A compatible ref selects a named route only when its first segment matches a
configured server; otherwise the remaining model ID goes to the legacy endpoint.
Choose server names carefully to avoid changing a pre-existing slash-containing
model ID's meaning. Named YAML URLs and the legacy env URL are independent settings;
pointing both at one gateway is an operator choice, not inheritance or synchronization.

**Keep the legacy base URL while its consumers remain.** Besides legacy direct IDs,
the compatible environment supplies embeddings and the `generate.image` script's
`providers.openaiCompatible`. Named chat routing does not replace those consumers.
The embedding model spec is persisted as an index key: do not casually rename it,
switch encoders or mix vector spaces during URL cleanup. Plan re-embedding separately.
Compose also uses the legacy URL/key for Anthropic. Smart Search's `...API_URL`
is another setting, not an alternate spelling of Core's `...BASE_URL`.

V3 discovers catalog models from models.dev metadata for configured runtime providers,
with bundled/cache fallback. It is not a list fetched from every gateway's `/models`,
nor proof a gateway serves every visible model.
`models.catalog.providers.<provider>` accepts `auto`, `enabled`, or `disabled`:

- `auto` uses configured credentials/endpoints; named compatible servers can enable
  the compatible provider even without the legacy base URL.
- `enabled` exposes that provider's catalog; it supplies neither credentials nor an adapter.
- `disabled` hides that provider and its aliases from catalog discovery; it does
  not remove credentials or serve as gateway authorization.

Catalog controls are **provider-wide**. Named compatible endpoints share
`openai-compatible` visibility; upstream provides no per-alias allowlist for v3
delegation. `agentCanSelect` is accepted but ignored in v3, and UI favorites are not
a restriction. Agents can select configured aliases and available catalog models.
Catalog visibility, provider authorization and subagent tool authority are separate;
enforce actual access at the credential/gateway boundary when needed.

`models.rules` changes reasoning/options/legacy classification, not access. Ordered
rules match the resolved canonical provider/model, then alias options and explicit
slot/run options take precedence. Capability overrides describe metadata, not routing
or authorization. See the [catalog and rules reference](https://github.com/stanley2058/lilac-mono/blob/main/docs/core-config-migrations.md#model-catalog-and-option-rules).

## Upgrade, verification and rollback

The image rollout belongs to the owner. Documentation/PR approval is not permission
to pull, deploy, recreate or restart services, edit Portainer, or change live config.
Use this procedure only for a separately authorized release.

1. **Review inputs.** Confirm Portainer's Git repository, ref, Compose path, additional
   files, Environment inputs, automatic-update policy and affected services. Git-backed
   stacks may apply a merge automatically; check the configured policy before merging.
   Git synchronization and pulling a newer image under a moving tag are distinct
   operations. Do not assume a polling interval or that one implies the other.
2. **Check compatibility before startup.** Privately record running and proposed build/image
   identities. Review release sources, config parser, data migrations, native protocol
   and matching Core/web/client versions. Preserve required image variants; do not add
   permanent pins, registries or source mounts. Compare actual builds, not just display
   names or tag strings. Check the fork's [upgrade and rollback reference](https://github.com/DF-wu/catalina-mono/blob/main/MIGRATIONS.md)
   for offline prerequisites and downgrade limits.
3. **Back up consistently.** Drain and stop producers as required by the release procedure.
   Preserve each instance's config, `native-surface.db`, other Core databases, managed
   blobs, required Redis state and credentials as a coordinated private set, including
   SQLite WAL state or consistent SQLite backups. Preserve permissions and mount paths.
   Verify recovery access before a schema-changing release; copying a live DB alone
   is insufficient.
4. **Apply only the approved update.** Use Portainer's existing workflow for the selected
   instances, preserving service/network/port/storage mappings. Do not run `compose up`
   against its checkout or rebuild locally. Upgrade matching Core/web/shared clients
   together and reload old browser tabs.
5. **Verify privately.** Compare actual and intended builds; check health/startup errors,
   effective config version, named routes, key-variable presence (never values), catalog,
   permissions and retained native settings/history. Offline parsing establishes structure
   only. Under separate functional-test authorization, verify a new chat, routing/streaming,
   retained resources, Discord behavior and ASR where configured. Never publish raw
   environment dumps or config snapshots.
6. **Recover as a matching set.** Stop affected producers and restore the compatible
   pre-upgrade image plus config/databases/blobs/state through the approved workflow.
   Older binaries alone cannot reverse schema changes. Before downgrading named-server
   support, restore supported refs/config: older builds may send `<server>/<model>`
   unchanged to the legacy endpoint. Check strict record/protocol compatibility even
   when schema numbers match. Backups cannot undo external tool effects. Never delete
   data or migration markers to force a downgrade.

## Source references

Use sources matching the installed build; `main` links evolve. They establish behavior,
not deployment authorization:

- [Fork parser](https://github.com/DF-wu/catalina-mono/blob/main/packages/utils/core-config/parse.ts)
  and [v3 schema/defaults](https://github.com/DF-wu/catalina-mono/blob/main/packages/utils/core-config/v3.ts)
- [Provider routing](https://github.com/DF-wu/catalina-mono/blob/main/packages/utils/model-provider.ts)
  and [catalog visibility](https://github.com/DF-wu/catalina-mono/blob/main/packages/utils/model-catalog.ts)
- [Compatible image scripts](https://github.com/DF-wu/catalina-mono/blob/main/docs/generate-image-openai-compatible.md)
  and [upstream configuration](https://github.com/stanley2058/lilac-mono/blob/main/docs/core-config.md)
