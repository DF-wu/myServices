# Catalina TTS

Catalina Voice Lab serves the Catalina and Claudia voices in Taiwanese Mandarin, English, and Japanese. Use Docker Compose 2.26 or later and Docker Engine 26 or later on a Linux x86-64 host. Docker Engine 28 or later is required to restrict the published loopback port to the host. [Docker port publishing](https://docs.docker.com/engine/network/port-publishing/)

## Deploy the stack

1. In your deployment manager, create a Docker Compose stack from this repository and choose one Compose path.
   - **NVIDIA CUDA** uses `catalina-tts/docker-compose.yml` with `/dev/nvidia0`, `/dev/nvidiactl`, `/dev/nvidia-uvm`, and the NVIDIA driver libraries under `/usr/lib`.
   - **AMD RX 570 Vulkan** uses `catalina-tts/docker-compose.rx570.yml`. Set `CATALINA_RX570_RENDER` to the RX 570 render node if it differs from `/dev/dri/renderD128`. In the stack environment, set `CATALINA_RX570_GID` to the numeric group ID reported by `stat -Lc %g` on that node.

   Both recipes pull their images anonymously from GHCR. [Portainer Git stack configuration](https://docs.portainer.io/user/docker/stacks/add#option-3-git-repository) · [Public Catalina Voice Lab images](https://github.com/DF-wu/catalina-voice-lab-models#deployment-images)
2. Set `CATALINA_MODEL_GITHUB_TOKEN` in the stack's deployment environment. Use a fine-grained GitHub token scoped to the private `DF-wu/catalina-voice-lab` repository with **Contents: Read-only**. Compose provides it as `/run/secrets/github_token` to the initializer. For CLI use, copy `.env.example` to the ignored `.env` file and pass it to Compose with `--env-file .env` from this directory. [Compose secrets](https://docs.docker.com/reference/compose-file/secrets/)
3. In the stack environment, set `CATALINA_MODEL=kanna` for Catalina or `CATALINA_MODEL=natsume` for Claudia. The selected model loads at startup and stays loaded until the service stops. To run both models, deploy two stacks with distinct names and `CATALINA_TTS_PORT` values. The default port is `8000`.

The initializer verifies the private runtime and decrypts and verifies the public bundle, which contains both M1 models. Allow approximately 9 GiB for the initial model download and unpacking, plus space for the images. Keep the stack name and its `runtime` and `models` volumes when changing models or switching GPUs. When upgrading from the earlier runtime, supply the GitHub token again to download the new runtime archive. The initializer reuses the prepared model bundle.

The API accepts `alloy` as the default `voice` value. You can omit `voice` or set `CATALINA_API_VOICE` in the stack to keep a client’s existing voice name. To use a bundled speed preset, set `CATALINA_VOICE_CONFIG` to `relaxed.json` or `brisk.json`. The default is `voice.json`.

## Verify speech

On the Docker host, the OpenAI-compatible Base URL defaults to `http://127.0.0.1:8000/v1`. Within the stack network, use `http://catalina-tts:8000/v1`. After the initializer exits with code zero, check `/health` and request a WAV file. Substitute your configured host port if needed.

```bash
curl --fail --silent --show-error http://127.0.0.1:8000/health
curl --fail --silent --show-error http://127.0.0.1:8000/v1/audio/speech \
  -H 'Content-Type: application/json' \
  --data '{"model":"catalina-tts","locale":"zh-TW","input":"你好，我在這裡。","response_format":"wav"}' \
  --output speech.wav
```

Use `zh-TW`, `en`, or `ja` as the locale.
