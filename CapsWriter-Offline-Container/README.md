# CapsWriter-Offline-Container

This recipe follows [fork-v4.0.0](https://github.com/DF-wu/CapsWriter-Offline-Container/releases/tag/fork-v4.0.0)
(`a9580edc`). Server and standalone Web both pull GHCR `latest` with
`pull_policy: always`. Server also serves an integrated console.

## Single-file Git deployment

Point Arcane GitOps or a Portainer Git stack at `CapsWriter-Offline-Container/docker-compose.yml`.
Supply variables in the manager's project or stack environment **before Compose interpolation**.
The tracked `.env` is optional for local use. A single-file sync needs no adjacent files,
overlays or profiles. The host hotword file must already exist.

| Default port | Service |
| --- | --- |
| 6016 | WebSocket dictation |
| 6017 | Integrated console at `/` and OpenAI-compatible API at `/v1` |
| 6018 | Standalone Web, mapped to container port 8080 |

All three ports bind to all interfaces by default. Restrict access to trusted networks.

- **Authentication.** Inject a strong `CAPSWRITER_HTTP_API_KEY` or `DF_API_KEY` privately. The first takes precedence. Compose rejects the configuration if both are missing or empty. Leave `CAPSWRITER_WEB_API_KEY` empty and `CAPSWRITER_WEB_ALLOW_PUBLIC_API_KEY=false`. Enter the key in the console to keep it out of public `/config.js`.
- **Remote standalone Web.** Set `CAPSWRITER_WEB_HOST` to the hostname browsers can reach, without a scheme or port. Compose derives the HTTP API base and adds the Web origin to CORS. With no host, the API base uses the browser's localhost and CORS allows only the localhost and 127.0.0.1 Web origins. For remote recording, use HTTPS for both services, set `CAPSWRITER_WEB_API_BASE` to the external API root and list the exact Web origins in `CAPSWRITER_HTTP_API_CORS_ORIGINS`. The integrated console uses the Server origin.
- **Settings.** The settings API defaults to off. Set `CAPSWRITER_SETTINGS_ENABLE=true` to enable it with the HTTP key. For console-managed fields, nonempty environment values override saved JSON, which overrides application defaults. Pass an explicit empty value such as `CAPSWRITER_NUM_THREADS=` to release a field. Removing that variable restores the Compose default of 16 threads.

## Upgrade from v3

Follow the [upstream migration guide](https://github.com/DF-wu/CapsWriter-Offline-Container/blob/fork-v4.0.0/docs/en/migration-v3-to-v4.md).
**Switching models or quantization removes the previous managed weights before the new download starts.**

1. Record the project name, Git revision, both running image revisions and digests, GPU mapping, ports, proxy routes and actual mount sources. Save the Compose file, manager environment and any key files privately. Confirm both old images are recoverable because `latest` changes.
2. Export browser transcripts before changing origins. Drain requests and stop the old services. Back up the contents below and any custom weights, preserving ownership and permissions. Verify the backups. For offline upgrades, prepare matching images, weights and runtimes in advance.
3. Keep the project name and mount sources to reuse existing data. Review injected overrides, especially the Web hostname and model selection. Sync the approved Git revision and recreate both services through the manager. Environment changes also require recreation.
4. Verify the deployment below before switching traffic. Keep the backups and avoid `docker compose down -v`.

| Container path | Data to preserve |
| --- | --- |
| `/app/models` | `CAPSWRITER_MODELS_SOURCE` defaults to `capswriter-server-models`. Keep any existing bind path writable by `appuser`. |
| `/app/settings` | `capswriter-server-settings` contains `server-settings.json`. |
| `/app/logs` | `capswriter-server-logs` contains Server logs. |
| `/app/hot-server.txt` | Read-only bind to an existing regular file. See `hot-server.example.txt` for the format. |

This recipe has no separate `/app/model-imports` mount. Before switching away from
`local`, save `/app/models/Qwen3-ASR/custom.gguf` and its checksum outside the volume.
Verify the backup, then move the file out of the model volume or detach its single-file
bind. Otherwise v4 can refuse the switch to protect the original.

## Model selection

### Musci and split Qwen

The default `qwen_asr` selection uses `musci-asr-qwen-1019-q4_k-imatrix.gguf`
with CrispASR CUDA 12. `CAPSWRITER_MODEL_IDLE_UNLOAD_SECONDS=0` keeps the model resident.
This recipe reserves NVIDIA devices even for CPU inference. It requires the NVIDIA
driver and Container Toolkit. Clock boost stays off.

- The v4 `musci-q4_k` alias selects the same imatrix file. Remove any old Q4_K URL override to restore the Compose source. Clear any obsolete `CAPSWRITER_QWEN_GGUF_SHA256` to use the built-in checksum.
- For [full Qwen GGUF](https://github.com/DF-wu/CapsWriter-Offline-Container/blob/fork-v4.0.0/docs/en/qwen-gguf-override.md), leave `CAPSWRITER_QWEN_GGUF_TEMPERATURE` (0–1) and `CAPSWRITER_QWEN_GGUF_MAX_TOKENS` (1–4096) empty for upstream defaults.
- To use official split Qwen, keep `qwen_asr` and pass both empty values below. Confirm the manager preserves the empty source. Omitting it restores Musci.

```dotenv
CAPSWRITER_QWEN_GGUF_SOURCE=
CAPSWRITER_QWEN_GGUF_SHA256=
```

Split Qwen defaults to `CAPSWRITER_LLAMA_BACKEND=auto` and
`CAPSWRITER_TESLA_P4_OPTIMIZATION=true`. A failed CUDA 11.8 / SM61 decoder probe stops startup.

### Optional Cohere Transcribe 2

[Cohere](https://github.com/DF-wu/CapsWriter-Offline-Container/blob/fork-v4.0.0/docs/en/cohere-transcribe-2.md)
runs locally on Linux x86-64 without a Cohere key. It ignores the Musci source,
checksum and Qwen decoding options. Returning to `qwen_asr` reuses those settings.
For standard Cohere on the existing GPU reservation, inject these values.

```dotenv
CAPSWRITER_MODEL_TYPE=cohere-transcribe-2.0
CAPSWRITER_COHERE_BACKEND=cuda
CAPSWRITER_INFERENCE_HARDWARE=auto
```

- The Cohere backend defaults to `cpu`. Forced CPU hardware conflicts with `cuda`.
- Standard `CAPSWRITER_COHERE_QUANTIZATION` defaults to `q6_k` and accepts `q4_k` or `q8_0`. Set `q8_0` before recreating an offline preview Q8_0 installation. `cohere-transcribe-2.0-nano` always uses Q8_0.
- Standard `CAPSWRITER_COHERE_FINAL_SECONDS` accepts integers from 0 to 64 and defaults to 15. The server merges segments for final dictation when the limit is zero or the recording exceeds it.
- `CAPSWRITER_COHERE_TRANSCRIPT_MODE` defaults to `verbatim` and also accepts `clean`. Leave HTTP prompts empty and omit temperature or set it to zero.

### Native long files

Full GGUF models support `capswriter-crispasr`. Isolation defaults to off.
With `CAPSWRITER_CRISPASR_ISOLATE_LONG_FILES=true`, the first native long-file request
loads a second model copy into RAM or VRAM. Another simultaneous native upload
receives HTTP 429. Keep at least two HTTP slots for concurrent `whisper-1` uploads.
Allow about 220 MiB of temporary disk per hour of stereo WAV in addition to the upload.

## Verify and roll back

1. Check both image revisions, Server `GET /health` and `GET /ready`, and standalone Web `GET /health`. Confirm `GET /v1/models` accepts the Bearer key and rejects unauthenticated requests.
2. Both Qwen variants report `qwen_asr`. For Musci, check Server logs for `Qwen full GGUF override requests the CrispASR CUDA backend` and confirm GPU use during transcription with `nvidia-smi`.
3. Test WebSocket dictation and upload known audio with `whisper-1` from both consoles. If settings are enabled, save a reversible change, restart to verify it and restore the original.
4. If listed, test `capswriter-crispasr` subtitles and `diarized_json`. The latter requires distinct left and right channels. Mono and dual-mono recordings return HTTP 400.

For rollback, drain traffic, save v4 settings, logs, recordings and transcripts separately,
then stop v4. Restore the previous Git revision, manager environment, mounts, volume contents,
weights and proxy routes. Recover both previous images by recorded digest and verify them
before restoring traffic. Reverting Git alone can pull a newer `latest`. Check readiness
and a short transcription on the restored Server before reconnecting clients.
