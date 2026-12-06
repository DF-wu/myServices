# Catalina TTS

Catalina Voice Lab serves the Catalina and Claudia voices in Taiwanese Mandarin, English, and Japanese. Use Docker Compose 2.26 or later and Docker Engine 26 or later on a Linux x86-64 host. Docker Engine 28 or later is required to restrict the published loopback port to the host. [Docker port publishing](https://docs.docker.com/engine/network/port-publishing/)

## Deploy the stack

1. In your deployment manager, create a Docker Compose stack from this repository and choose one Compose path.
   - **NVIDIA CUDA** uses `catalina-tts/docker-compose.yml` on a host with NVIDIA Container Toolkit configured for Docker. Set `CATALINA_NVIDIA_DEVICE` to a GPU index or UUID from `nvidia-smi -L` to select a GPU. The default is index `0`. [Docker Compose GPU access](https://docs.docker.com/compose/how-tos/gpu-support/)
   - **NVIDIA Tesla P4** and other Pascal GPUs (compute capability 6.x) use `catalina-tts/docker-compose.p4.yml`. It needs the same NVIDIA Container Toolkit setup and runs in FP16 by default, using about 2.3–2.5 GiB of GPU memory, so it fits on an 8 GB P4 next to CapsWriter. On an otherwise idle card, set `CATALINA_PRECISION=fp32` for about 10% more speed; it needs 4.3–4.7 GiB. The P4 is passively cooled and slows down above about 88 °C, so keep the chassis fans responsive to its temperature.
   - **AMD RX 570 Vulkan** uses `catalina-tts/docker-compose.rx570.yml`. Set `CATALINA_RX570_RENDER` to the RX 570 render node if it differs from `/dev/dri/renderD128`. In the stack environment, set `CATALINA_RX570_GID` to the numeric group ID reported by `stat -Lc %g` on that node.

   All recipes pull their images anonymously from GHCR. [Portainer Git stack configuration](https://docs.portainer.io/user/docker/stacks/add#option-3-git-repository) · [Public Catalina Voice Lab images](https://github.com/DF-wu/catalina-voice-lab-models#deployment-images)
2. Set `CATALINA_MODEL_KEY` in the stack's deployment environment to the M1 age identity, the line that starts with `AGE-SECRET-KEY-`. Copy it from the private M1 deployment key document. Compose provides it as `/run/secrets/model_key` to the initializer, which deletes its copy before it exits. No GitHub token is needed. For CLI use, copy `.env.example` to the ignored `.env` file and pass it to Compose with `--env-file .env` from this directory. [M1 deployment key (private)](https://github.com/DF-wu/catalina-voice-lab/releases/download/tts-v1-keys/M1-DEPLOYMENT-KEY.md) · [Compose secrets](https://docs.docker.com/reference/compose-file/secrets/)
3. The default model is Catalina (`kanna`). Set `CATALINA_MODEL=natsume` in the stack environment for Claudia. The selected model loads at startup and stays loaded until the service stops. To run both models, deploy two stacks with distinct names and `CATALINA_TTS_PORT` values. The default port is `8000`.

All recipes use the M1.2 runtime and the M1 model bundle. The images use the M1 release-line tags `service-bundle-M1` and `service-cuda-M1`, `service-p4-M1`, or `service-rx570-M1`. Each tag moves to the latest M1 patch release; the recipes set `pull_policy: always`, so every redeployment picks up the newer image. To stay on one release, use a tag such as `service-p4-M1.3`. [Image tags](https://github.com/DF-wu/catalina-voice-lab-models/blob/master/RELEASING.md#image-tags) The initializer downloads the encrypted runtime and model parts anonymously, verifies their SHA-256 checksums, and decrypts them with the key. The initializer script itself is fetched from the M1.2 commit of the public repository and checked against its SHA-256 before it runs. Allow approximately 9 GiB for the initial model download and unpacking, plus space for the images. Keep the stack name and its `runtime` and `models` volumes when changing models or switching GPUs. Once both are prepared, you can clear the key by setting `CATALINA_MODEL_KEY` to an empty value. Keep the variable defined, because Compose requires it for the secret. [M1.2 release](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/M1.2)

To upgrade a stack that used `CATALINA_MODEL_GITHUB_TOKEN`, replace that variable with `CATALINA_MODEL_KEY` and redeploy with the same volumes. The initializer prepares the M1.2 runtime and reuses the verified models. Stacks already on M1.1 also prepare the M1.2 runtime on their next deployment, which needs the key once. When adopting a later release, update its initializer script and runtime URLs, their checksums, and any required image tags.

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
