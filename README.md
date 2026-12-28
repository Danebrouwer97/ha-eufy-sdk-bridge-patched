# eufy-sdk bridge (patched)

A Home Assistant app repository with one app: the official
[eufy-sdk bridge](https://github.com/mega-yfue/ha-eufy-sdk-addon) plus **push-to-talk**, **door event
recordings** and **the indoor camera's recordings**. The app's [README](eufy_sdk_bridge_patched/README.md) explains why the patches exist and
what they change; [HISTORY.md](HISTORY.md) has what changed when.

This is a stopgap. The changes are meant for the official
[ha-eufy-sdk-bridge](https://github.com/mega-yfue/ha-eufy-sdk-bridge), and this repository goes away
once a release includes them.

## Install

1. In Home Assistant: **Settings → Apps → App store → ⋮ → Repositories**, add
   `https://github.com/Danebrouwer97/ha-eufy-sdk-bridge-patched`.
2. Install **eufy-sdk bridge (patched)**. Home Assistant builds it from the official image plus the
   patches, which takes a minute.
3. Stop the official eufy-sdk bridge app and set it not to start on boot. eufy allows one active login
   per account, so only one bridge can run.
4. Fill in the same options as the official app, and start it.

## Layout

| Path | What it is |
|---|---|
| `eufy_sdk_bridge_patched/` | The app. `Dockerfile` builds FROM the official app image and applies `runtime.patch`; `config.yaml` is generated from the official one. |
| `patches/0001-Push-to-talk-…patch` | Push-to-talk (`/talk`, `BRIDGE_TALK_ALLOW`), tests included. |
| `patches/0002-Door-event-recordings-…patch` | Door event recordings (`/events`, `/event-thumb`, `/event-video`), tests included. |
| `patches/0003-Report-param-1131-…patch` | Param 1131 as `deviceStatus` where a model's table leaves it unnamed, so the integration keeps those cameras' Connectivity sensors. Tests included. |
| `patches/0004-Indoor-camera-recordings-…patch` | The standalone indoor camera's recordings: its events (with `tags`), and its continuous recording (`/timeline`, `/playback`, `/recording-status`). Tests included. |
| `patches/0005-Pan-and-tilt-…patch` | Pan and tilt on the Indoor Cam C220, which turns but never answers the SDK's answered write: sent straight and not waited for. Tests included. |
| `patches/0006-The-camera-s-playback-slot-…patch` | One camera playback at a time, as a slot a newer playback can take over (stop, wait for the camera to settle, start). Tests included. |
| `patches/0007-A-newer-clip-takes-the-camera-…patch` | `/playback`: a newer clip cancels the one playing instead of answering 409. Tests included. |
| `patches/0008-Export-a-range-…patch` | `/export`: a range of the continuous recording as one mp4, made by a job in pieces. Tests included. |
| `patches/0009-Continuous-recording-as-a-growing-HLS-…patch` | `/hls`: the continuous recording as a growing HLS playlist that plays from its first frames. Tests included. |
| `patches/0010-The-playback-slot-holds-up-…patch` | Fixes from a review of 0006–0009: a stream between pieces gives the camera up at once, a paused player doesn't hold it, an event download claims the slot, the DB lock stays within `hardMs`. Tests included. |
| `patches/0011-events-serves-the-last-good-list-…patch` | `/events` answers with the camera's last good list (`stale: true`, `at`) while its station doesn't answer, and asks the plaintext query five times. Tests included. |
| `patches/0012-Live-audio-from-a-camera-that-counts-its-audio-seal-…patch` | Opens the C220's sealed live audio, whose length field counts the seal's tag and nonce, so eufy-sdk passed it on as ciphertext (official issue #307). Tests included. |
| `patches/0013-The-indoor-camera-s-event-list-…patch` | The indoor camera's event list reads through `sendSetPayload`, since eufy-sdk 0.7.0 removed `sendControlLevel2`. Tests updated. |
| | The patches apply in order with `git am` on the official bridge; `runtime.patch` is all of them minus tests. They're what goes upstream. |
| `scripts/check-upstream.sh` | Checks the official app for a new version, applies the patches to its bridge, runs the bridge's tests and builds the app. |
| `scripts/make-app-config.py` | Writes the app's `config.yaml` from the official one. |
| `.github/workflows/check-upstream.yml` | Runs the check daily. It opens a pull request when an update passes, and an issue when it doesn't. |

## Licences

The app files are derived from [ha-eufy-sdk-addon](https://github.com/mega-yfue/ha-eufy-sdk-addon)
(MIT, © mega-yfue) and are under the MIT licence in [LICENSE](LICENSE). The patches modify
[ha-eufy-sdk-bridge](https://github.com/mega-yfue/ha-eufy-sdk-bridge) (Apache-2.0, © mega-yfue) and is
offered under the same Apache-2.0 licence, in [LICENSE-APACHE](LICENSE-APACHE). Changed files are listed
in the patches themselves.

Not affiliated with eufy, Anker or the official bridge project.
