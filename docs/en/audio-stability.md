# Stable playback and alarm

German version: [docs/de/audio-stability.md](../de/audio-stability.md).

## Alarm while the radio is playing

On Android the alarm tone briefly takes the audio focus and lets other apps keep playing at a lower level. The running radio drops to 30 %. The app then starts the alarm station and ends the tone once the station plays.

Starting the station takes the audio focus back. Android does not report the end of the lowered level in that case, so the app clears it itself whenever a stream starts. The alarm station plays at the alarm volume instead of staying at 30 % for good.

If the stream does not play, the tone keeps ringing, so a silent station never makes anyone oversleep.

## Silence at a track change

The stall watchdog restarts the stream when no sound has been played out for 15 seconds while the app shows playing. Until now it counted arriving data: a growing buffer and new track titles (ICY). If the output hung at a track change while the server kept sending, the watchdog still saw progress and never stepped in. Playback stayed silent until someone restarted the station.

Now only the playback position counts, that is sound actually played out. If the backend resets the position (media_kit does at every stream discontinuity), the new value becomes the baseline.

The log records player state changes, errors and track changes, so a long run on Windows can be read back: silence, restart and track change line up in time.

A soak test with a simulated stream runs 80 track changes with random faults (hanging output, endless buffering, server end, drop) and checks after each one that sound comes back.

## Android Auto: voice control, no autoplay, no pop-ups

- Voice control: the app offers `playFromSearch` and `playFromMediaId` to the assistant. "Play LINEFM" without a station name starts the last or the first station.
- No autoplay: connecting the car and browsing the station list start nothing. The autoplay setting only applies once the app is in the foreground on the phone.
- No pop-ups in the car: Android Auto shows only messaging notifications on the car display. The alarm notification stays on the phone; switching to the alarm station only shows the new station in the playback view.

The check on the Desktop Head Unit (DHU) with evidence is still open.
