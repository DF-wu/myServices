# Catalina TTS

Catalina Voice Lab serves the Catalina and Claudia voices in Taiwanese Mandarin, English, and Japanese. This stack uses the CUDA runtime on a Linux x86-64 host with `/dev/nvidia0`, `/dev/nvidiactl`, `/dev/nvidia-uvm`, and the NVIDIA driver libraries under `/usr/lib`.

For a Portainer Docker Standalone Git stack, set the Compose path to `catalina-tts/docker-compose.yml`. Select a GitHub Container Registry credential that can pull the private Catalina Voice Lab images. In stack Environment, set `CATALINA_MODEL_GITHUB_TOKEN` to a token with read access to the private model-key release. Set `CATALINA_TTS_PORT` if port `8000` is already in use. [Portainer stack configuration](https://docs.portainer.io/user/docker/stacks/add) · [Compose secrets](https://docs.docker.com/reference/compose-file/secrets/)

The model initializer verifies and unpacks the encrypted release into the `models` named volume. It exits after preparing the bundle, and subsequent runs reuse the verified volume. Allow approximately 9 GiB for the initial model download and unpacking, plus space for the images. The TTS container reads the bundle and loads voices on demand.

On the Docker host, use `http://127.0.0.1:8000/v1` as the OpenAI-compatible Base URL. Within the stack network, use `http://catalina-tts:8000/v1`. Send requests to `/v1/audio/speech` with `model: catalina-tts`, `voice: catalina` or `claudia`, and `locale: zh-TW`, `en`, or `ja`. Check `/health` on the same host and port.
