# eufy-sdk bridge (patched)

A local copy of the official [eufy-sdk bridge](https://github.com/mega-yfue/ha-eufy-sdk-addon) Home
Assistant app, with patches on top: **push-to-talk through a camera's speaker**, **door event recordings** (the
station's event list, each event's picture and its video), and the `deviceStatus` name that keeps two
cameras' Connectivity sensors. It runs instead of the official
app, not beside it.

Live sound from the cameras was the first half of the original patch. The official bridge has it since 0.8.0
(app 0.9.0): `/audio/<serial>` as a second go2rtc source, re-encoded to Opus for WebRTC. So it's no longer
patched here.

## Why the patches exist

**Push-to-talk.** There was no way to talk to whoever was at the door from Home Assistant, although the eufy
app can. The eufy library inside the bridge
([@mega-yfue/eufy-sdk](https://www.npmjs.com/package/@mega-yfue/eufy-sdk)) has `talkback()`, which sends AAC
audio to the camera's speaker, but the bridge has no route that takes audio *to* a camera.

**Door event recordings.** The eufy app lists a doorbell's recorded events with a picture each and plays
them. The official bridge's `/recordings` (0.8.0) covers a HomeBase 3's recordings of the current day only, by
name, without pictures or kinds. A Chime T8020 holding a T8210 doorbell's events needs the station's own event
list over several days.

## What it changes

All changes are in the bridge (`/app` in the image). The file is `runtime.patch`: the patches in `../patches/`
minus their tests.

| Change | What it does |
|---|---|
| `src/talkback-route.mjs`, new | `POST /talk/<serial>?format=s16le\|alaw`: plays the streamed body through the camera's speaker. It encodes with ffmpeg to AAC-LC 16 kHz and only works during a live view (an open `/stream`), so it never wakes a camera. |
| `src/config.mjs` | `BRIDGE_TALK_ALLOW` lists who may talk; the default is loopback and the Supervisor network `172.30.32.0/23`. The bridge's HTTP has no auth, and LAN devices must not be able to speak through the door. |
| `src/station-events.mjs`, new | `GET /events/<serial>?days=7`: the camera's recorded events from its station's database (newest first: start, end, length, ring/person/motion). `GET /event-thumb/<serial>/<id>`: each event's picture (cached, newest 300 per camera). `GET /event-video/<serial>/<id>`: its video as an mp4 with range requests (cached, newest 30), downloaded from the station with its keyframes decrypted (eufy-sdk issue #385), so no cipher key or owner account is needed. |
| `src/http-routes.mjs`, `server.mjs` | Wire the routes in. |
| `src/device-view.mjs` | Reports param 1131 as `deviceStatus` where a model's own property table leaves it unnamed (`unknown_1131` on a T8210C doorbell and a T8W11C indoor camera under eufy-sdk 0.6.0). The integration only creates a device's Connectivity sensor when `deviceStatus` is present, so without this those two cameras lose it. |

The bridge's test suite passes with the patches: 410 tests, 13 of them new.

### Why talk-back doesn't go through go2rtc

go2rtc can pass a microphone backchannel, but not from one go2rtc to another over RTSP. This was
tested with 1.9.9: the bridge's RTSP server never offers the backchannel track. Home Assistant's own
go2rtc pulls the bridge over RTSP, so a browser's microphone can't reach the bridge that way.

Instead, a small Home Assistant integration (`eufy_talk`, kept in the owner's home-setup project) takes microphone audio over
Home Assistant's websocket and streams it to `/talk`. A Talk button in a dashboard page sends it. The same
integration serves the door event list, pictures and videos to the dashboard.

## Updating when the official app updates

A GitHub workflow in this repository (`.github/workflows/check-upstream.yml`) checks the official app
every day. When there's a new version, it applies the patches to that version's bridge, runs the bridge's
tests, builds this app on it, and opens a pull request with the update. Merging the pull request makes
Home Assistant offer the update for this app.

If a patch no longer applies or a test fails, it opens an issue instead, and Home Assistant keeps
running the current version.

## When the changes land upstream

Pull requests to [ha-eufy-sdk-bridge](https://github.com/mega-yfue/ha-eufy-sdk-bridge) are planned.
Once a released version includes both:

1. Stop this app and set it not to start on boot.
2. Install and start the official app.
3. Uninstall this app.

The eufy integration keeps working throughout, because both apps use the same port and the same
bridge identity.

## Install

This repository: add `https://github.com/Danebrouwer97/ha-eufy-sdk-bridge-patched` under
**Settings → Apps → App store → ⋮ → Repositories**, then install **eufy-sdk bridge (patched)**.
