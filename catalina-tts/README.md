# Catalina TTS with Drama3

The stack starts one speech.cpp server with Drama3 and both voices, `kanna` (Catalina) and `natsume` (Claudia). Open `http://127.0.0.1:8000/` on the Docker host to try them in **Speak**. The API base URL is `http://127.0.0.1:8000/v1`. [speech.cpp server and page](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md)

## Deploy

Use [`docker-compose.yml`](docker-compose.yml) on a Linux x86-64 host with Docker Engine 28 or later and the Compose plugin. Set `CATALINA_MODEL_KEY` to the existing Catalina age identity in the deployment manager's stack environment. CLI users can copy [`.env.example`](.env.example) to `.env`. [Existing identity (private)](https://github.com/DF-wu/df-voice-lab/releases/download/tts-v1-keys/M1-DEPLOYMENT-KEY.md)

| GPU | Stack settings |
| --- | --- |
| NVIDIA RTX 3080 | The default `nvidia` variant uses `nvidia.com/gpu=0`. To select another GPU, set `CATALINA_GPU_DEVICE` to a name from `nvidia-ctk cdi list`. The CDI spec must include the Vulkan driver and ICD. |
| AMD RX 570 | Set `CATALINA_DRAMA3_VARIANT=rx570` and `CATALINA_GPU_DEVICE=/dev/dri/renderD128`. Use `ls -l /dev/dri/by-path` to find the correct amdgpu render node. |
| NVIDIA Tesla P4 | Use the NVIDIA settings and set `CATALINA_TTS_PORT=58000` to keep the legacy port. Check Vulkan availability and free VRAM before migrating an M2 stack. |

```sh
docker compose up -d
docker compose logs -f catalina-tts
```

Compose pulls the published GPU variant from GHCR. On the first start the container verifies and installs both encrypted voice files and downloads the 20.8 GB Drama3 model. The `drama3-data` volume preserves the files and resumes an interrupted model download. Later starts reuse the volume. Allow at least 30 GB of free disk and 32 GiB of system RAM. Drama3 uses available VRAM and offloads experts to the CPU. [Published images](https://github.com/DF-wu/catalina-voice-lab-models/pkgs/container/catalina-voice-lab-models) · [Drama3 memory requirements](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/models/drama3.md#devices-and-memory)

The service binds directly to host loopback so speech.cpp serves its built-in page. Use a free `CATALINA_TTS_PORT` for each instance. Container clients need access to the host's loopback namespace. Clients that reached the old P4 service over the LAN now use SSH forwarding. Forward the configured port at both ends, using your own SSH login and host.

```sh
ssh -N -L 8000:127.0.0.1:8000 user@docker-host
```

In **Speak**, select `kanna` or `natsume`, enter text, and play or save the generated audio. Drama3 understands inline cues such as `[whispers]` and `[laughs]`. Use `none` to let it choose a voice from the text. Transcribe, Live and Talk require selecting their respective models in the page. Downloads from the page are cached in the `drama3-data` volume. Selecting another synthesis model replaces Drama3 for that running process. Restart the service to load Drama3 and the two configured voices again. [Page controls](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/server.md#the-page) · [Drama3 voice files and cues](https://github.com/nyosegawa/speech.cpp/blob/HEAD/docs/models/drama3.md)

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

Redeploy the stack to pull the latest published image for the selected GPU. GitHub Actions checks for a new stable speech.cpp release weekly and can also run on demand. Use `docker compose exec catalina-tts speech --version` to check the running version. [Image workflow](https://github.com/DF-wu/catalina-voice-lab-models/actions/workflows/drama3.yaml)

For clients moving from M2, set `voice` on each request, omit `model` or set it to `drama-3`, and remove the old `locale` and `speed` fields. Pick WAV or PCM explicitly if your client previously requested MP3. To roll back, redeploy the archived M2 recipe with the original stack name and model key so it can reuse the original `data` volume. Keep that volume until the migration is verified. [Archived M2 recipes](https://github.com/DF-wu/catalina-voice-lab-models#deploy)
