# Catalina TTS

Catalina Voice Lab serves the Catalina and Claudia voices in Taiwanese Mandarin, English, and Japanese. This recipe uses the RTX 3080 setup with direct NVIDIA driver mounts. The private project also provides a standalone Compose recipe for NVIDIA Container Toolkit and RX 570 deployments. [Catalina Voice Lab deployment guide](https://github.com/DF-wu/catalina-voice-lab/blob/master/runtime/deploy/public-ghcr.md)

## Deploy

Use a Linux x86-64 Docker Standalone host with Docker Engine 26 or later, Docker Compose 2.26 or later, `/dev/nvidia0`, `/dev/nvidiactl`, `/dev/nvidia-uvm`, and the NVIDIA driver libraries under `/usr/lib`. Allow about 9 GiB for the initial model download and unpacking, plus space for the images. The host needs access to GHCR and GitHub Releases. Use Docker Engine 28 or later to keep the published loopback port reachable only from the host. [Docker port publishing](https://docs.docker.com/engine/network/port-publishing/)

1. In your deployment manager, create a Docker Compose stack from this repository. Use `catalina-tts/docker-compose.yml` as the Compose path. Docker pulls the public `service-bundle` and `service-cuda` tags anonymously. [Portainer Git stack configuration](https://docs.portainer.io/user/docker/stacks/add#option-3-git-repository) · [Public deployment images](https://github.com/DF-wu/catalina-voice-lab-models#deployment-images)
2. In the stack environment, set `CATALINA_MODEL_GITHUB_TOKEN` to a fine-grained GitHub token with **Contents: Read-only** access to the private `DF-wu/catalina-voice-lab` repository. Compose exposes the value as `/run/secrets/github_token` in the `catalina-models` initializer only. [Compose secrets](https://docs.docker.com/reference/compose-file/secrets/)
3. Set `CATALINA_TTS_PORT` if you need a host port other than `8000`, then deploy.

For CLI deployment, copy `.env.example` to the Git-ignored `.env` in this directory and set the token before running the command below. [Environment template](.env.example)

```bash
docker compose --env-file .env up --pull always --wait
```

On first boot, the initializer downloads and checks the private runtime archive, obtains the decryption key from the private `tts-v1-keys` release, then decrypts and verifies the public M1 model bundle from `tts-v1.1`. It writes the verified files to the `runtime` and `models` volumes and exits. `catalina-tts` starts after the initializer succeeds and mounts both volumes read-only. [Public M1 model bundle](https://github.com/DF-wu/catalina-voice-lab-models/releases/tag/tts-v1.1)

## Verify speech

Check that `catalina-models` exits with code zero and `catalina-tts` becomes healthy. On the Docker host, the OpenAI-compatible base URL defaults to `http://127.0.0.1:8000/v1`. Within the Compose network, use `http://catalina-tts:8000/v1`. Use your configured host port when running the following commands on the host.

```bash
curl --fail --silent --show-error http://127.0.0.1:8000/health
curl --fail --silent --show-error http://127.0.0.1:8000/v1/audio/speech \
  -H 'Content-Type: application/json' \
  --data '{"model":"catalina-tts","voice":"catalina","locale":"zh-TW","input":"你好，我在這裡。","response_format":"wav"}' \
  --output catalina.wav
```

Use `catalina` or `claudia` as the voice and `zh-TW`, `en`, or `ja` as the locale. The first speech request may take longer while the service loads the voice.

## Update and redeploy

- To refresh the images in Portainer, choose **Pull and redeploy** and enable **Re-pull image and redeploy**. The CLI command above also refreshes both tags. [Portainer redeploy options](https://docs.portainer.io/user/docker/stacks/edit#pull-and-redeploy)
- Public CI tests initializer checksum rejection and volume reuse, then exercises the CUDA image entrypoint with a CPU fixture. Verify speech on the GPU host after changing images or the runtime. [Public image build and tests](https://github.com/DF-wu/catalina-voice-lab-models#build-and-verify)
- Keep the same stack name and retain both volumes to reuse the installed runtime and model. When both volumes already contain the selected runtime and models, Compose can redeploy with `CATALINA_MODEL_GITHUB_TOKEN` set to an empty value. Supply a valid token again when either volume needs initialization.
- To update the private runtime, set `CATALINA_RUNTIME_TAG` and the archive SHA-256 anchor in Compose using the same upstream release. To roll back the runtime, restore the previous pair. Compose reuses the earlier runtime if it is still in the volume. [Compose file](docker-compose.yml)
