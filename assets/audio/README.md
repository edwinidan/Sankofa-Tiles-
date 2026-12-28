# Game audio

The board uses `background_music.mp3` in a loop. Music pauses between boards and resumes at the same position.

Each tap uses `faces/<style>_<tile ID>.wav`. Both copies of a tile share the same sound. New faces need a mono PCM WAV for each style. The audio lifecycle test checks the Flutter asset manifest against every tile and style.

Match cues rise from `match_1.wav` to `match_5.wav`. Longer streaks keep the fifth tone while the `break_<style>.wav` impact grows through 20 pairs. Every fifth match adds `break_spark.wav`.

The `cheer_*.wav` clips play on a separate voice channel at combo milestones and the final pair. Players can turn them off with Combo Voice. Sound Effects also mutes the voice.

The win file includes a 170 ms lead before the fanfare. The result screen plays `star_1.wav` through `star_3.wav`.

The unlock animation cues `open.wav` at 1.05 seconds and `discover.wav` at 2.25 seconds. Fast-forwarding or using reduced motion skips any pending lock click.

See AUDIO_CREDITS.md in the project root for sources.
