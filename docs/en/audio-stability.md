# Stable playback and alarm

German version: [docs/de/audio-stability.md](../de/audio-stability.md).

## Alarm while the radio is playing

On Android the alarm tone briefly takes the audio focus and lets other apps keep playing at a lower level. The running radio drops to 30 %. The app then starts the alarm station and ends the tone once the station plays.

Starting the station takes the audio focus back. Android does not report the end of the lowered level in that case, so the app clears it itself whenever a stream starts. The alarm station plays at the alarm volume instead of staying at 30 % for good.

If the stream does not play, the tone keeps ringing, so a silent station never makes anyone oversleep.

## Android Auto: voice control, no autoplay, no pop-ups

- Voice control: the app offers `playFromSearch` and `playFromMediaId` to the assistant. "Play LINEFM" without a station name starts the last or the first station.
- No autoplay: connecting the car and browsing the station list start nothing. The autoplay setting only applies once the app is in the foreground on the phone.
- No pop-ups in the car: Android Auto shows only messaging notifications on the car display. The alarm notification stays on the phone; switching to the alarm station only shows the new station in the playback view.

The check on the Desktop Head Unit (DHU) with evidence is still open.
