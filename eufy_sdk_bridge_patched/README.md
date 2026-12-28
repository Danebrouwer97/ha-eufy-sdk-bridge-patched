# eufy-sdk bridge (patched)

A local copy of the official [eufy-sdk bridge](https://github.com/mega-yfue/ha-eufy-sdk-addon) Home
Assistant app, with patches on top: **push-to-talk through a camera's speaker**, **door event recordings** (the
station's event list, each event's picture and its video), the `deviceStatus` name that keeps two
cameras' Connectivity sensors, and **the indoor camera's recordings** (its events, and its continuous recording's
timeline and playback). It runs instead of the official app, not beside it.

Live sound comes from the official bridge (since 0.8.0, app 0.9.0), as `/audio/<serial>`, a second go2rtc
source re-encoded to Opus for WebRTC. It plays in real time since go2rtc 1.11.0 (official app 0.10.0 and later), so the
twelfth patch that worked around go2rtc 1.9's ADTS reader is gone.

## Why the patches exist

**Push-to-talk.** There was no way to talk to whoever was at the door from Home Assistant, although the eufy
app can. The eufy library inside the bridge
([@mega-yfue/eufy-sdk](https://www.npmjs.com/package/@mega-yfue/eufy-sdk)) has `talkback()`, which sends AAC
audio to the camera's speaker, but the bridge has no route that takes audio *to* a camera.

**Door event recordings.** The eufy app lists a doorbell's recorded events with a picture each and plays
them. The official bridge's `/recordings` (0.8.0) covers a HomeBase 3's recordings of the current day only, by
name, without pictures or kinds. A Chime T8020 holding a T8210 doorbell's events needs the station's own event
list over several days.

**Indoor camera recordings.** A standalone Indoor Cam C220 (T8W11) records continuously to its card, and the eufy
app shows that recording as a timeline to play from. The bridge had no way to read it, and the door event routes
didn't work for this camera: it answers the database only in its own way, and sends its videos on another
channel.

## What it changes

All changes are in the bridge (`/app` in the image). The file is `runtime.patch`: the patches in `../patches/`
minus their tests.

| Change | What it does |
|---|---|
| `src/talkback-route.mjs`, new | `POST /talk/<serial>?format=s16le\|alaw`: plays the streamed body through the camera's speaker. It encodes with ffmpeg to AAC-LC 16 kHz and only works during a live view (an open `/stream`), so it never wakes a camera. |
| `src/config.mjs` | `BRIDGE_TALK_ALLOW` lists who may talk; the default is loopback and the Supervisor network `172.30.32.0/23`. The bridge's HTTP has no auth, and LAN devices must not be able to speak through the door. |
| `src/station-events.mjs`, new | `GET /events/<serial>?days=7`: the camera's recorded events from its station's database (newest first: start, end, length, ring/person/motion). `GET /event-thumb/<serial>/<id>`: each event's picture (cached, newest 300 per camera). `GET /event-video/<serial>/<id>`: its video as an mp4 with range requests (cached, newest 30), downloaded from the station with its keyframes decrypted (eufy-sdk issue #385), so no cipher key or owner account is needed. |
| `src/station-events.mjs`, changed by the fourth patch | The same routes for a standalone indoor camera (T8W11): it is read level-2, one day at a time (10008 for the days, then 10017 per day), and its videos come on channel 101. Every event gets `tags` (motion, sound, person, pet, vehicle, ring) from its trigger and its crop-picture rows; the indoor camera's `kind` is its first tag. |
| `src/station-events.mjs`, changed by the thirteenth patch | The indoor camera's level-2 reads go out as a 1306 set-payload through `sendSetPayload`, sealed by the session: eufy-sdk 0.7.0 removed `sendControlLevel2`, and since then seals every command at the session's level. |
| `src/station-events.mjs`, changed by the eleventh patch | `/events` answers `{events, at, stale: false}` (`at`: when the station answered, epoch ms). While the station isn't connected, doesn't answer or is in its 10-minute backoff, it answers the camera's last good list instead, at most 24 h old (`EVENTS_STALE_MAX_MS`), as `{events, at, stale: true}`; without one, a 502 `{error}` as before. The plaintext records query is asked five times, 3 s apart (was three). |
| `src/continuous.mjs`, new | The indoor camera's continuous recording, with the eufy app's commands (6000/6001). `GET /timeline/<serial>?from=<s>&to=<s>`: its recorded spans (at most 7 days). `GET /playback/<serial>?start=<s>&seconds=5..120&speed=1\|4`: an mp4 of any moment, with range requests and `X-Clip-Start`/`X-Clip-End` (Unix ms), one at a time per camera. `GET /recording-status/<serial>`: whether continuous recording, motion and sound detection and audio recording are on, from the settings the camera reports when it connects, and the card's free MB. Every request is checked before it is sent: only these reads pass, and nothing writes to the camera or its card. Other cameras answer 404. |
| `src/continuous.mjs`, changed by the sixth and seventh patches | One playback at a time per camera, as a slot every user claims (a clip, a stream, an export). A newer clip takes it over: the running playback is stopped and the bridge waits until the camera's trailing frames have stopped (measured and logged; `PLAYBACK_SETTLE_QUIET_MS` / `PLAYBACK_SETTLE_MAX_MS`), and the new clip gets the rest of the cancelled one's DB-lock turn. A cancelled clip answers 409 `{cancelled: true}`. |
| `src/playback-export.mjs`, new | `POST /export/<serial>?start=<s>&end=<s>` (at most 30 minutes), `GET /export/<id>`, `GET /export/<id>/file`, `DELETE /export/<id>`: a range of the continuous recording as one mp4. It plays in pieces of at most 90 s, each its own short playback inside the DB lock, joined on keyframes without a re-encode or a lost frame. An export never takes the camera from a clip or stream; it waits and goes on afterwards. |
| `src/playback-stream.mjs`, `src/mpegts.mjs`, new | `POST /hls/<serial>?start=<s>&speed=1\|4`, then `GET /hls/<serial>/<id>/index.m3u8` and its `.ts` segments, `POST /hls/<serial>/<id>/stop`: the continuous recording as a growing (EVENT) HLS playlist that plays from its first segments, with `EXT-X-PROGRAM-DATE-TIME` per segment. The bridge writes the MPEG-TS itself (no ffmpeg); the camera plays in pieces of at most 20 s and stops while a minute is buffered ahead of the viewer. |
| `src/http-routes.mjs`, `src/http-util.mjs`, `server.mjs` | Wire the routes in; `serveFileRange` (range requests) in `http-util.mjs`. |
| `src/device-view.mjs` | Reports param 1131 as `deviceStatus` where a model's own property table leaves it unnamed (`unknown_1131` on a T8210C doorbell and a T8W11C indoor camera under eufy-sdk 0.6.0). The integration only creates a device's Connectivity sensor when `deviceStatus` is present, so without this those two cameras lose it. |
| `src/sealed-audio.mjs`, new; `src/client.mjs`, changed by the twelfth patch | Live sound from the Indoor Cam C220 (T8W11). It seals each audio frame as eufy-sdk opens one (AES-256-GCM under the latest keyframe's media key, `tag ‖ nonce ‖ ciphertext` after the 16-byte header), but its length field counts tag, nonce and ciphertext, so the SDK passed the ciphertext on as AAC and `/audio` answered 404 (official issue #307). The bridge wraps the SDK's `LiveStream.audioPayload`: an aac-lc frame that isn't ADTS and whose length covers the rest is opened in that layout; a frame that doesn't open keeps the SDK's answer. |
| `src/ptz-direct.mjs`, new; `src/ws-server.mjs`, changed by the fifth patch | Pan and tilt on the Indoor Cam C220 (T8W11): it turns but never answers eufy-sdk's answered write, so through the SDK each tap failed after 30 s and queued the next. `device.action` left/right/up/down for that model goes out straight on the session the SDK would use (the live stream's while one runs), with its seal, and isn't waited for. Other cameras and presets are unchanged. |

The bridge's test suite passes with the patches: 649 tests, 86 of them new.

### Why talk-back doesn't go through go2rtc

go2rtc can pass a microphone backchannel, but not from one go2rtc to another over RTSP. This was
tested with 1.9.9: the bridge's RTSP server never offers the backchannel track. Home Assistant's own
go2rtc pulls the bridge over RTSP, so a browser's microphone can't reach the bridge that way.

The official bridge 0.9.0 added its own `POST /talkback/<serial>` with a go2rtc backchannel, but it only
answers loopback and takes AAC, so Home Assistant can't reach it. `/talk` stays.

Instead, a small Home Assistant integration (`eufy_talk`, kept in the owner's home-setup project) takes microphone audio over
Home Assistant's websocket and streams it to `/talk`. A Talk button in a dashboard page sends it. The same
integration serves the door event list, pictures and videos, and the indoor camera's timeline and clips, to the
dashboard.

## Updating when the official app updates

A GitHub workflow in this repository (`.github/workflows/check-upstream.yml`) checks the official app
every day. When there's a new version, it applies the patches to that version's bridge, runs the bridge's
tests, builds this app on it, and opens a pull request with the update. Merging the pull request makes
Home Assistant offer the update for this app.

If a patch no longer applies or a test fails, it opens an issue instead, and Home Assistant keeps
running the current version.

## When the changes land upstream

Pull requests to [ha-eufy-sdk-bridge](https://github.com/mega-yfue/ha-eufy-sdk-bridge) are planned.
Once a released version includes all four:

1. Stop this app and set it not to start on boot.
2. Install and start the official app.
3. Uninstall this app.

The eufy integration keeps working throughout, because both apps use the same port and the same
bridge identity.

## Install

This repository: add `https://github.com/Danebrouwer97/ha-eufy-sdk-bridge-patched` under
**Settings → Apps → App store → ⋮ → Repositories**, then install **eufy-sdk bridge (patched)**.
