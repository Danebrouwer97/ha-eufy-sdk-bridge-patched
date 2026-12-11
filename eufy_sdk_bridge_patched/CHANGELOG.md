# Changelog

## 0.9.0-audio.4

- Pan and tilt work again on the Indoor Cam C220 (T8W11). eufy-sdk 0.6.0 waits up to 30 s for the camera to
  answer a rotate and runs them one at a time; this camera turns but never answers, so each tap failed after 30 s
  ("did not answer command 1700") and the next one waited behind it. Its directions now go out straight on the
  session the SDK would use, with the same seal, and aren't waited for (`src/ptz-direct.mjs`, fifth patch). Other
  cameras and presets are unchanged. 439 bridge tests pass.

## 0.9.0-audio.3

- The standalone indoor camera's recordings (Indoor Cam C220, T8W11; the camera is its own station). Fourth patch,
  `src/continuous.mjs` and changes to `src/station-events.mjs`:
  - `GET /events/<serial>` now lists its event recordings. It ignores the SDK's database query, so it is read the
    way it answers: level-2, often in plaintext, one day at a time (10008 for the days, then 10017 per day).
    `/event-video` takes its media from channel 101; a picture it doesn't serve is a 404.
  - Every event has `tags` (motion, sound, person, pet, vehicle, ring): what started it, then what was seen in it.
    The indoor camera's `kind` is its first tag; the doorbell's `kind` is unchanged. Ids can have 14 digits.
  - `GET /timeline/<serial>?from=<s>&to=<s>`: the continuous recording's spans (at most 7 days per request).
  - `GET /playback/<serial>?start=<s>&seconds=5..120&speed=1|4`: an mp4 of any moment of it, with range requests
    and `X-Clip-Start`/`X-Clip-End` (Unix ms of its first and last frame). One at a time per camera (409 while
    another runs), kept 10 minutes.
  - `GET /recording-status/<serial>`: whether continuous recording, motion and sound detection and audio
    recording are on, from the settings the camera reports when it connects, and the card's free MB.
  - Only read requests: the timeline and playback requests are checked before every send, and nothing writes to
    the camera or its card. Other cameras answer 404 `{"error":"unsupported"}`. 433 bridge tests pass.

## 0.9.0-audio.2

- The Connectivity sensors of a T8210C doorbell and a T8W11C indoor camera are back. eufy-sdk 0.6.0 reads
  their param 1131 (deviceStatus) as `unknown_1131`, since their model tables don't name it, and the
  integration (0.8.0) only creates a device's Online sensor when `deviceStatus` is present. The bridge now also
  reports it as `deviceStatus` when a model's table leaves it unnamed (`src/device-view.mjs`, third patch).

## 0.9.0-audio.1

- Rebuilt on the official eufy-sdk bridge app 0.9.0 (bridge 0.8.0, eufy-sdk 0.6.0). Its own changes come with it:
  more honest availability, instant live view for battery cameras, the new `transcode_h264`, `transcode_width`
  and `local_event_refresh` options, and more (see the official changelog).
- Live camera audio is no longer patched: the official bridge serves `/audio/<serial>` itself and adds it to each
  go2rtc stream, re-encoded to Opus for WebRTC.
- Push-to-talk (`/talk/<serial>`, `BRIDGE_TALK_ALLOW`) and door event recordings (`/events`, `/event-thumb`,
  `/event-video`) are ported as before. The recordings module is now `src/station-events.mjs`, since the
  official bridge has a `recordings.mjs` of its own (HomeBase 3, current day). Both patches now have tests: 408
  pass.

## 0.8.2-audio.2

- Door event recordings: `GET /events/<serial>?days=7` lists a camera's recorded events (newest first: start,
  end, ring/person/motion) from its station's own database; `GET /event-thumb/<serial>/<id>` serves each event's
  picture (cached, newest 300 per camera); `GET /event-video/<serial>/<id>` serves its video as an mp4 (range
  requests; cached, newest 30). The video is downloaded from the station and its keyframes decrypted with the
  key derived from the code in the download answer (as in eufy-sdk issue #385), so no cipher key or owner
  account is needed. Verified on a Chime T8020 with a T8210 doorbell: 2048x1536 H.264 + AAC, zero decode errors.
  See `recordings.patch`.

## 0.8.2-audio.1

- First release: the official eufy-sdk bridge app 0.8.2 (bridge 0.7.2) plus live camera audio
  (`/audio/<serial>`, added to each go2rtc stream as Opus) and push-to-talk (`/talk/<serial>`).
