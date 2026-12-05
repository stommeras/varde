# Sound

How the game sounds. [SPEC.md](../../SPEC.md) has the pitch and the design targets.

Code makes every sound, as it makes the terrain and the sprites, so there are no sound files to
license. `audio/synth.gd` renders buffers of samples from a seed when a run starts and returns them
as looping `AudioStreamWAV`s. It holds no nodes, so tests check that the same seed gives the same
buffer, that nothing clips, and that a loop has no click at its seam. If a sound can't be made well
in code, it may use a CC0 recording, and the issue for that sound says why.

## Rules for the web build

- Every filter runs in the synth, before the buffer plays. The web build's default "Sample" playback
  hands sounds to the browser's own audio, where Godot's bus effects and `AudioStreamGenerator`
  don't run.
- Loops play with "Stream" playback (`AudioServer.PLAYBACK_TYPE_STREAM`), which Godot mixes itself.
  In "Sample" playback the web build loops a buffer by starting it again when the browser reports it
  has ended, which leaves a gap at every loop. Short one-off sounds can stay on "Sample", where they
  start sooner.
- The browser holds audio until the first click or key. The title screen needs one to start a run,
  so the game's sound never waits for it.

## Wind

The wind is quiet in calm air and sounds in gusts (`audio/wind_sound.gd`). In a gust a rumble and a
whistle with a wandering band come in, louder with height. Both follow `Wind.gust()` on the clock
that moves the trees and particles, so a gust is heard as the leaves blow.

- `Wind.gust()` goes from calm to full in about a second, which sounded abrupt, so the sound eases
  each gust in and out more slowly (`WindSound.swell()`).
- The filters are baked into the buffers, so the wind grows brighter by shifting the mix from the
  rumble to the whistle. Gusts also play the whistle faster, which raises its pitch.
- A full gust plays at about -42 dB on the shore and -33 dB on the summit, and the whistle speeds
  up to 1.05 times. At 6 dB louder and 1.15 times the wind sounded intense and shrill at full
  volume.
- In calm air a soft breath of wind plays now and then, picked from a few rendered variants.
- The wind keeps playing while the pause menu is open, so the volume slider can be heard.

## Still to come

The sea, rivers, footsteps, the varde, paper, birds, night sounds and the reveal motif each have an
issue in milestone 7. Music is at most a few notes at the reveal.

## Tried and rejected

- **A rumble that keeps playing in calm air.** On the summit it sounded like a storm in a wind
  tunnel.
- **Loops on "Sample" playback.** The web build left a gap at every loop.
