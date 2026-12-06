# History

What changed and when. Newest first; the details are in `git log`.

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
