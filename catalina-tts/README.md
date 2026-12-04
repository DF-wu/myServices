# Catalina TTS

Catalina Voice Lab serves the Catalina and Claudia voices in Taiwanese Mandarin, English, and Japanese. Use Docker Compose 2.26 or later and Docker Engine 26 or later on a Linux x86-64 host. Docker Engine 28 or later is required to restrict the published loopback port to the host. [Docker port publishing](https://docs.docker.com/engine/network/port-publishing/)

## Deploy the stack

1. In your deployment manager, create a Docker Compose stack from this repository and choose one Compose path.
   - **NVIDIA CUDA** uses `catalina-tts/docker-compose.yml` with `/dev/nvidia0`, `/dev/nvidiactl`, `/dev/nvidia-uvm`, and the NVIDIA driver libraries under `/usr/lib`.
   - **AMD RX 570 Vulkan** uses `catalina-tts/docker-compose.rx570.yml`. Set `CATALINA_RX570_RENDER` to the RX 570 render node if it differs from `/dev/dri/renderD128`. In the stack environment, set `CATALINA_RX570_GID` to the numeric group ID reported by `stat -Lc %g` on that node.

   Both recipes pull their images anonymously from GHCR. [Portainer Git stack configuration](https://docs.portainer.io/user/docker/stacks/add#option-3-git-repository) · [Public Catalina Voice Lab images](https://github.com/DF-wu/catalina-voice-lab-models#deployment-images)
2. Set `CATALINA_MODEL_GITHUB_TOKEN` in the stack's deployment environment. Use a fine-grained GitHub token scoped to the private `DF-wu/catalina-voice-lab` repository with **Contents: Read-only**. Compose provides it as `/run/secrets/github_token` to the initializer. For CLI use, copy `.env.example` to the ignored `.env` file and pass it to Compose with `--env-file .env` from this directory. [Compose secrets](https://docs.docker.com/reference/compose-file/secrets/)
3. Set `CATALINA_TTS_PORT` if the default host port `8000` is in use, then deploy. Allow approximately 9 GiB for the initial model download and unpacking, plus space for the images.

The initializer checks the private runtime archive against the SHA-256 in Compose, obtains the model key from the private release, and decrypts and verifies the public model bundle. It writes to the `runtime` and `models` named volumes and exits. The TTS service starts after a successful exit and mounts both volumes read-only. To switch GPUs on the same host, select the other file for the same Compose project and keep the volumes. For a runtime update, use the release tag and archive SHA-256 from the same upstream release.

## Verify speech

On the Docker host, the OpenAI-compatible Base URL defaults to `http://127.0.0.1:8000/v1`. Within the stack network, use `http://catalina-tts:8000/v1`. After the initializer exits with code zero, check `/health` and request a WAV file. Substitute your configured host port if needed.

```bash
curl --fail --silent --show-error http://127.0.0.1:8000/health
curl --fail --silent --show-error http://127.0.0.1:8000/v1/audio/speech \
  -H 'Content-Type: application/json' \
  --data '{"model":"catalina-tts","voice":"catalina","locale":"zh-TW","input":"你好，我在這裡。","response_format":"wav"}' \
  --output catalina.wav
```

Use `catalina` or `claudia` as the voice and `zh-TW`, `en`, or `ja` as the locale. The first speech request may take longer while the service loads the voice.
