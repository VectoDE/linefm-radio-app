# Stable playback and alarm

German version: [docs/de/audio-stability.md](../de/audio-stability.md).

## Alarm while the radio is playing

On Android the alarm tone briefly takes the audio focus and lets other apps keep playing at a lower level. The running radio drops to 30 %. The app then starts the alarm station and ends the tone once the station plays.

Starting the station takes the audio focus back. Android does not report the end of the lowered level in that case, so the app clears it itself whenever a stream starts. The alarm station plays at the alarm volume instead of staying at 30 % for good.

If the stream does not play, the tone keeps ringing, so a silent station never makes anyone oversleep.
