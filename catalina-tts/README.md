# Catalina TTS

Catalina TTS serves the Catalina and Claudia voices in Taiwanese Mandarin, English, and Japanese through an OpenAI-compatible speech API. These recipes are copies of the published ones; the deployment guide, settings, and troubleshooting are in the Catalina TTS repository. [Deployment guide](https://github.com/DF-wu/catalina-voice-lab-models#deploy)

| GPU | Recipe | Image |
| --- | --- | --- |
| NVIDIA RTX 20 series and newer | `docker-compose.yml` | `M2-cuda` |
| NVIDIA Tesla P4 and other Pascal cards | `docker-compose.p4.yml` | `M2-p4` |
| AMD RX 570 | `docker-compose.rx570.yml` | `M2-rx570` |

The P4 recipe publishes the API on all interfaces at port `58000` by default; the others publish on loopback at port `8000`.

## Deploy

1. Create a stack from one recipe. NVIDIA recipes need the NVIDIA Container Toolkit; the RX 570 recipe needs `CATALINA_RX570_GID`, the group ID from `stat -Lc %g /dev/dri/renderD128`.
2. In the stack environment, set `CATALINA_MODEL_KEY` to the age identity (the `AGE-SECRET-KEY-…` line of the private key document) and `CATALINA_MODEL` to `kanna` (Catalina, the default) or `natsume` (Claudia). [Key document (private)](https://github.com/DF-wu/catalina-voice-lab/releases/download/tts-v1-keys/M1-DEPLOYMENT-KEY.md)
3. Deploy. The first start downloads and installs the encrypted release (about 4.6 GiB) into the stack's `data` volume, which takes a few minutes. Later starts reuse the volume. Keep the key in the stack environment: patch releases that bring a new encrypted archive, such as a runtime fix, need it to install.

`M2-<gpu>` follows the latest M2 patch, which arrives on redeployment. A new voice version means changing the tag, for example to `M3-p4`. To run both voices, deploy two stacks with different names and ports.

## Verify

```bash
curl --fail http://127.0.0.1:8000/health
curl --fail http://127.0.0.1:8000/v1/audio/speech \
  -H 'Content-Type: application/json' \
  --data '{"model":"tts-1","input":"你好，我在這裡。","locale":"zh-TW","response_format":"wav"}' \
  --output speech.wav
```

Use port `58000` for the P4 recipe. From a container in the same stack, the Base URL is `http://catalina-tts:8000/v1`.

## Migrating from the M1 recipes

The M1 recipes ran an init container and kept the runtime and weights in the `runtime` and `models` volumes. The new recipe uses one container and a `data` volume, so the first deployment needs `CATALINA_MODEL_KEY` in the stack environment. After it is healthy, remove the leftover `catalina-models` container and the stack's `runtime` and `models` volumes.
