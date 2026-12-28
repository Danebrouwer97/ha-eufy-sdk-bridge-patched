# History

What changed and when. Newest first; the details are in `git log`.

- **2026-12-28** 0.11.0-audio.3: a thirteenth patch fixes the indoor camera's event list, whose level-2 read
  called a session method eufy-sdk 0.7.0 removed. Found on the camera after 0.11.0-audio.2 went in.
- **2026-12-28** 0.11.0-audio.2: a new twelfth patch opens the Indoor Cam C220's sealed live audio, which eufy-sdk
  0.7.0 and later passed on as ciphertext (official issue #307). 0.11.0-audio.1 was installed and taken back the
  same day for lacking that sound.
- **2026-12-28** 0.11.0-audio.1: rebuilt on the official app 0.11.0 (bridge 0.10.0), skipping 0.10.0, which drained
  battery cameras. Its go2rtc 1.11.0 fixes the audio stamping, so the twelfth patch is dropped; the other eleven
  were ported to the official bridge's split HTTP routes.
- **2026-12-22** 0.9.0-audio.7: a twelfth patch for choppy live audio. go2rtc's ADTS reader stamped the
  cameras' audio 5.6 times faster than real time; ffmpeg now reads `/audio` and publishes it to go2rtc over RTSP.
- **2026-12-16** 0.9.0-audio.6: an eleventh patch for the doorbell's event list. Its Chime T8020 drops the records
  query for hours at a time, and /events answered 502 all that while; it now serves the last good list (at most a
  day old) with `stale: true` and `at`, and asks the plaintext query five times instead of three.
- **2026-12-11** 0.9.0-audio.5: five patches for the indoor camera's playback. A per-camera playback slot where a
  newer playback takes the camera (stop, wait for the camera to settle, start), so a jump no longer waits for the
  clip fetched ahead; range downloads as a job (`/export`); and the recording as a growing HLS playlist (`/hls`)
  for playback that starts from the first frames.
- **2026-12-11** 0.9.0-audio.4: a fifth patch makes pan and tilt work on the indoor camera (T8W11) again. It turns
  but never answers eufy-sdk's answered write, so each tap failed after 30 s and queued the next; its directions now
  go out unanswered.
- **2026-12-11** 0.9.0-audio.3: a fourth patch for the standalone indoor camera (T8W11). Its event recordings are
  listed (read level-2, a day at a time) and play, every event gets `tags`, and three new routes read its continuous
  recording: `/timeline`, `/playback` and `/recording-status`. Tested on synthetic fixtures; the request shapes were
  verified on the camera beforehand.
- **2026-12-05** 0.9.0-audio.2: a third patch reports param 1131 as `deviceStatus` where a model's table leaves it
  unnamed, so the T8210C doorbell and the T8W11C indoor camera keep their Connectivity sensors under the official
  integration 0.8.0.
- **2026-12-05** Rebuilt on the official app 0.9.0 (bridge 0.8.0). The official bridge serves live camera audio
  itself now, so that half of the original patch was dropped; push-to-talk and the door event recordings were
  ported as two patches with tests. The upstream check had missed that the old patch stopped applying (a pipe
  without `pipefail`); it now fails properly, and applies every patch in `patches/` in order.
- **2026-11-22** Door event recordings: the station's event list, each event's picture and its video.
- **2026-11-21** First version: the official app plus one patch for live camera audio and push-to-talk, with the
  daily upstream check. It moved here from home-setup the same day.
