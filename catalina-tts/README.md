# Catalina TTS with Drama3

The stack starts one speech.cpp server with Drama3 and both voices, `kanna` (Catalina) and `natsume` (Claudia). Open `http://127.0.0.1:8000/` on the Docker host to try them in **Speak**. The API base URL is `http://127.0.0.1:8000/v1`. [speech.cpp server and page](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md)

## Prepare the host

1. Use Linux x86-64, Docker Engine 28 or later and Docker Compose 2.24.4 or later. NVIDIA hosts need the Container Toolkit with a CDI spec that includes the Vulkan driver and ICD. Use `nvidia-ctk cdi list` to select the GPU. RX 570 hosts need the amdgpu driver and the card's render node.
2. On the Docker host, follow the Voice Lab guide to download and verify the [Drama3 model](https://huggingface.co/sakasegawa/drama-3-GGUF), encode `kanna.voice.gguf` and `natsume.voice.gguf`, and build the local image with Compose. The NVIDIA build produces `df-voice-lab-speech:vulkan`. Use the Voice Lab RX 570 override to build `df-voice-lab-speech:vulkan-rx570`. Both builds fetch and verify the latest stable speech.cpp Vulkan release. [Voice Lab asset and build guide (private)](https://github.com/DF-wu/df-voice-lab/blob/master/runtime/drama3/README.md#準備模型與角色)
3. Set `CATALINA_DRAMA3_MODEL_DIR` and `CATALINA_DRAMA3_REFS_DIR` to the absolute directories on the Docker host. Enter them in the stack environment in your deployment manager. For Compose CLI use, copy `.env.example` to `.env` in this directory and fill them in. The model directory must contain `Drama-35B-A3B-v3-Q4_K.gguf`. The references directory must contain both encoded voice files.

Allow about 21 GB for the model and at least 32 GiB of system RAM. Drama3 uses available VRAM for the model and offloads experts to the CPU as needed. RTX 3080 and RX 570 have been tested. RX 570 is best suited to offline jobs. Confirm that `speech devices` lists the P4 and that enough VRAM is free before migrating a P4 stack. [Drama3 memory requirements](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/models/drama3.md#devices-and-memory)

## Deploy

| GPU | Compose files | Stack settings |
| --- | --- | --- |
| NVIDIA RTX 3080 | `docker-compose.yml` | Set `CATALINA_NVIDIA_DEVICE` for a CDI index or GPU UUID other than `0`. |
| AMD RX 570 | `docker-compose.yml` followed by `docker-compose.rx570.yml` | Set `CATALINA_RX570_RENDER` if the RX 570 is on a different render node than `/dev/dri/renderD128`. |
| NVIDIA Tesla P4 | `docker-compose.p4.yml`, which includes the NVIDIA recipe | Set `CATALINA_TTS_PORT=58000` to keep the old port number. The listener uses loopback. |

Keep the Compose files together in the Git checkout. From `catalina-tts/` run the command for your GPU.

```sh
docker compose up -d --wait --wait-timeout 240
docker compose -f docker-compose.yml -f docker-compose.rx570.yml up -d --wait --wait-timeout 240
CATALINA_TTS_PORT=58000 docker compose -f docker-compose.p4.yml up -d --wait --wait-timeout 240
```

The service binds directly to host loopback so speech.cpp serves its built-in page. Use a free `CATALINA_TTS_PORT` for each instance. Container clients need access to the host's loopback namespace. Clients that reached the old P4 service over the LAN now use SSH forwarding. Forward the configured port at both ends, using your own SSH login and host.

```sh
ssh -N -L 8000:127.0.0.1:8000 user@docker-host
```

In **Speak**, select `kanna` or `natsume`, enter text, and play or save the generated audio. Drama3 understands inline cues such as `[whispers]` and `[laughs]`. Use `none` to let it choose a voice from the text. Transcribe, Live and Talk require selecting their respective models in the page. Downloads from the page use the `speech-cache` volume. Selecting another synthesis model replaces Drama3 for that running process. Restart the service to load Drama3 and the two configured voices again. [Page controls](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md#the-page) · [Drama3 voice files and cues](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/models/drama3.md)

## Use the API

```sh
base=http://127.0.0.1:8000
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

Build the matching image again from the Voice Lab checkout to pick up a newer speech.cpp release, then recreate the stack with the same settings. The Docker host must have the new local image before redeployment. Use `docker compose exec catalina-tts speech --version` with the same Compose file arguments to check the running version.

For clients moving from M2, set `voice` on each request, omit `model` or set it to `drama-3`, and remove the old `locale` and `speed` fields. Pick WAV or PCM explicitly if your client previously requested MP3. To roll back, redeploy the archived M2 recipe with the original stack name and model key so it can reuse the original `data` volume. Keep that volume until the migration is verified. [Archived M2 recipes](https://github.com/DF-wu/catalina-voice-lab-models#deploy)
