# Audio credits

**Status: PLACEHOLDER AUDIO for alpha 0.1.**

- Files: all `placeholder_*.wav` sound effects and `placeholder_music_loop.ogg`.
- Source: generated for EIGHT by `tools/placeholder_audio.py`, an AI-assisted Python standard-library synthesizer. The 72-second stereo music loop is encoded to Ogg Vorbis with ffmpeg. The generator uses oscillators and filtered noise with no external samples or recordings.
- Rights: created for this repository; no third-party license applies.
- Authorship: code-generated audio. Replace with human-created sound effects and music for production.
- In-game mix: repeated horde hit, death, and experience cues have longer spacing. Boss, player hurt, and ending cues have four reserved voices. Horde and spear cues play below boss attacks and player damage.
- Recording priorities: give the bow its own release, the guard block its own impact, and the perfect dodge a cue distinct from item pickups. Check each cue under music and crowd noise before replacing the temporary recording.
- Replacing: keep the file names (or update the `SFX` table in `eight/scripts/run.gd` and the `Music` node in `eight/scenes/run.tscn`).
