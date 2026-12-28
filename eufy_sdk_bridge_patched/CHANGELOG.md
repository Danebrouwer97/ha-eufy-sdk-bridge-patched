# Changelog

## 0.11.0-audio.3

- **The indoor camera's event list works again** (thirteenth patch, `src/station-events.mjs`). Its level-2 reads
  used a session method eufy-sdk 0.7.0 removed, so `/events` for the C220 answered 502 on 0.11.0-audio.1 and .2.
  They now go through the SDK's `sendSetPayload`, which the session seals at level 2 by itself.

## 0.11.0-audio.2

- **Live sound from the Indoor Cam C220 again** (twelfth patch, `src/sealed-audio.mjs`). Since eufy-sdk 0.7.0
  (official app 0.10.0) its live audio frames are sealed (AES-256-GCM under the stream's media key), but their
  length field also counts the seal's tag and nonce, so eufy-sdk didn't open them and passed ciphertext on as
  AAC; the official bridge then answers 404 for its `/audio` (official issue #307). The bridge now opens such
  a frame in that layout. 649 bridge tests pass (86 from the patches, five skip).

## 0.11.0-audio.1

- Rebuilt on the official eufy-sdk bridge app 0.11.0 (bridge 0.10.0, eufy-sdk 0.8.0), skipping 0.10.0: that one kept
  standalone battery cameras awake by re-reading the device list every 30-60 s. The official app adds the
  `no_audio` and `vault_password` options, automatic re-login, siren actions and HomeBase 3 storage.
- **The twelfth patch is dropped.** The official app bundles go2rtc 1.11.0, which stamps AAC by frame count, so
  live audio plays in real time without the ffmpeg detour (official bridge #286).
- The other eleven patches are ported to the official bridge's split `http-routes.mjs` (routes in `routes/`): the
  patches' routes stay in its dispatcher, and `serveFileRange` moved to `http-util.mjs`. Their own `getDevices()`
  calls now use the official kept device list, so they wake nothing either. 646 bridge tests pass (83 from the
  patches, five skip).

## 0.9.0-audio.7

- **Live audio plays in real time** (twelfth patch, `go2rtc-config.mjs`). The cameras' live sound was choppy:
  go2rtc 1.9's ADTS reader, used for `/audio`, stamps every frame from a 90 kHz wall clock on a 16 kHz track, so
  the audio ran 5.6 times faster than real time in every consumer, Home Assistant's WebRTC included. Each camera's
  audio source is now ffmpeg reading `/audio` and publishing AAC to go2rtc over RTSP, stamped by sample count
  (re-encoded at 64 kbit/s, because ffmpeg can't copy ADTS into RTSP). 479 bridge tests pass; one skips without ffmpeg.

## 0.9.0-audio.6

- **`/events` keeps answering while the station doesn't** (eleventh patch, `src/station-events.mjs`). A Chime T8020
  holding a T8210 doorbell's events drops the records query for hours at a time; /events then answered 502 for each
  10-minute backoff. The camera's last good list is now kept, and served while its station isn't connected, doesn't
  answer or is in its backoff: `200 {events, at, stale: true}`, filtered to the days and count asked. A fresh answer
  is `{events, at, stale: false}`; `at` is when the station answered (epoch ms). Lists older than 24 h
  (`EVENTS_STALE_MAX_MS`) aren't served, and without one the 502 stays.
- The plaintext records query is asked five times, 3 s apart (was three): at most 15 s in the DB lock, as long as
  the encrypted read's own timeout, so an /events that falls back stays near 30 s. 480 bridge tests pass.

## 0.9.0-audio.5

- Faster playback of the indoor camera's continuous recording, and range downloads. Five patches (0006–0010):
  - **One camera playback at a time, with preemption** (`src/continuous.mjs`): every user of the camera's playback (a
    clip, a stream, an export) claims a per-camera slot. A newer one can take it: the running playback is stopped
    (6001 cmd 3) and the bridge waits until the camera's trailing frames have stopped before the next starts. The
    settle is measured from those frames and logged; `PLAYBACK_SETTLE_QUIET_MS` / `PLAYBACK_SETTLE_MAX_MS` tune it
    (300 / 2000 ms).
  - **`/playback`: a newer clip takes the camera** instead of answering 409 (a jump no longer waits for the minute
    being fetched ahead), and gets what is left of the cancelled playback's DB-lock turn. A cancelled clip answers
    409 `{cancelled: true}`.
  - **`/export`: a range as one mp4, made by a job** (`src/playback-export.mjs`). `POST /export/<serial>?start&end`
    (at most 30 minutes), `GET /export/<id>`, `GET /export/<id>/file`, `DELETE /export/<id>`. Played in pieces of at
    most 90 s, joined on keyframes without a re-encode; an export never takes the camera from a clip or stream and
    waits while one plays.
  - **`/hls`: the continuous recording as a growing HLS playlist** that plays from its first frames
    (`src/playback-stream.mjs`, `src/mpegts.mjs`, MPEG-TS written by the bridge itself, no ffmpeg).
    `POST /hls/<serial>?start&speed`, then `index.m3u8` and its segments, `POST …/stop`. The camera plays in pieces
    of at most 20 s and stops once a minute is buffered ahead.
  - **Who gets the camera** (0010): a clip takes it from a clip, a stream or an export; a stream from all but an
    event download; an event download from all (it now claims the slot too, so an export can't start a piece while
    it runs); an export from none. A stream waiting between pieces gives the camera up at once, and only segment
    requests count as watching, so a paused player no longer holds the camera (its stream ends "idle"). The DB lock
    is held at most `hardMs` including the settle, and bridge shutdown stops every playback, not only streams.
  - Still only read requests: every 6000/6001 goes through the request check. 478 bridge tests pass.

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
