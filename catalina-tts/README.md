# Catalina TTS with Drama3

The default model serves both Drama3 voices, `kanna` (Catalina) and `natsume` (Claudia), through speech.cpp. The API base URL is `http://<docker-host>:8000/v1`.

## Deploy

Use [`docker-compose.yml`](docker-compose.yml) on a Linux x86-64 host with Docker Engine 28 or later and the Compose plugin. For Drama3, set `CATALINA_MODEL_KEY` to the existing Catalina age identity in the deployment manager's stack environment. CLI users can copy [`.env.example`](.env.example) to `.env`. [Copy the deployment key (private)](https://github.com/DF-wu/df-voice-lab/blob/master/README.md#catalina-部署金鑰)

| GPU | Stack settings |
| --- | --- |
| NVIDIA RTX 3080 | The default `nvidia` variant uses `nvidia.com/gpu=0`. To select another GPU, set `CATALINA_GPU_DEVICE` to a name from `nvidia-ctk cdi list`. The CDI spec must include the Vulkan driver and ICD. |
| AMD RX 570 | Set `CATALINA_DRAMA3_VARIANT=rx570` and `CATALINA_GPU_DEVICE=/dev/dri/renderD128`. Use `ls -l /dev/dri/by-path` to find the correct amdgpu render node. |
| NVIDIA Tesla P4 | Use the NVIDIA settings and set `CATALINA_TTS_PORT=58000` to keep the legacy port. Check Vulkan availability and free VRAM before migrating an M2 stack. |

```sh
docker compose up -d
docker compose logs -f catalina-tts
```

Compose pulls the published GPU variant from GHCR. speech.cpp downloads and verifies the selected model on first use. The `drama3-data` volume retains the model cache and the installed Drama3 voices. The default Drama3 model is 20.8 GB. Allow at least 30 GB of free disk and 32 GiB of system RAM for that model. [Published images](https://github.com/DF-wu/catalina-voice-lab-models/pkgs/container/catalina-voice-lab-models) · [Drama3 memory requirements](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/models/drama3.md#devices-and-memory)

Compose publishes TCP port 8000 on all host IPv4 interfaces by default. Set `CATALINA_TTS_PORT` to change the host port and `CATALINA_TTS_BIND` to select a host interface. Point an existing reverse proxy at the published host address and port. Containers in the same Compose project can use `http://catalina-tts:8000/v1`.

speech.cpp serves its built-in page in loopback mode. This recipe listens on `0.0.0.0` inside the container to serve the API through Docker's published port. [speech.cpp access rules](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md#access)

## Select a model

Set `CATALINA_MODEL_ID` in the stack environment and redeploy. It defaults to `drama-3:q4_k`. Use a name or a `NAME:TYPE` value from the catalog, such as `qwen3-tts-0.6b:q4_k`. To list the catalog in the image, run:

```sh
docker compose run --rm --no-deps --entrypoint speech catalina-tts models
```

The preinstalled `kanna` and `natsume` voices apply to Drama3. Other models use their own voices and API endpoints. Read the active model ID, supported options, and voices from `GET /v1/models`. [speech.cpp model catalog](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/cli.md#speech-models)

## Use the API

| Client field | Value |
| --- | --- |
| Base URL | `http://<docker-host>:8000/v1` or the existing reverse proxy URL ending in `/v1` |
| API key | Leave blank for direct access, or enter `unused` if the client requires a value. Use the reverse proxy's API key when it enforces authentication. |
| Model ID | The ID returned by `GET /v1/models`. The default is `drama-3`. |
| Voice | For Drama3 use `kanna` (Catalina) or `natsume` (Claudia). |
| Response format | `wav` for a complete file or `pcm` with `stream_format: "sse"` for SSE |

The stack starts speech.cpp with `--cors-origin '*'` so browser clients can call the API from any origin. `CATALINA_MODEL_KEY` unlocks the voice files during installation. [speech.cpp server options](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md#access)

```sh
base=http://docker-host:8000
curl -fsS "$base/health"
curl -fsS "$base/v1/models"

# Complete WAV. Headers report the seed and stop reason.
curl -fsS "$base/v1/audio/speech" -H 'Content-Type: application/json' \
  -d '{"model":"drama-3","voice":"kanna","input":"你好，我在這裡。","seed":173,"response_format":"wav"}' \
  -D speech.headers -o speech.wav

# Streaming PCM16LE frames as base64 SSE events.
curl -fsSN "$base/v1/audio/speech" -H 'Content-Type: application/json' \
  -d '{"voice":"natsume","input":"[whispers] 先進來吧。","response_format":"pcm","stream_format":"sse"}'
```

Drama3 outputs 44.1 kHz mono. Omit `stream_format` with `response_format: "pcm"` for raw streamed PCM. For WAV, check `X-Speech-Stop: complete`. For SSE, check the final event's `stop` and read `X-Sample-Rate` for playback. The first actual synthesis may take longer while the model warms up. [Speech request and response fields](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md#speech)

## Update or roll back

Redeploy the stack to pull the latest published image for the selected GPU. GitHub Actions checks for a new stable speech.cpp release weekly and can also run on demand. Use `docker compose exec catalina-tts speech --version` to check the running version. [Image workflow](https://github.com/DF-wu/catalina-voice-lab-models/actions/workflows/drama3.yaml)

For clients moving from M2, set `voice` on each request, omit `model` or set it to `drama-3`, and remove the old `locale` and `speed` fields. Pick WAV or PCM explicitly if your client previously requested MP3. To roll back, redeploy the archived M2 recipe with the original stack name and model key so it can reuse the original `data` volume. Keep that volume until the migration is verified. [Archived M2 recipes](https://github.com/DF-wu/catalina-voice-lab-models#deploy)
