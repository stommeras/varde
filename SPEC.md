# Varde spec

Varde is a calm, run-based exploration game. You land on an unknown island with a blank map.
Somewhere stands the true summit, the highest top on the island. Lines of old vardes mark the way up
some of the mountains, and a note at the top of each line tells you which way a higher top stands.
You choose which mountain to climb, and the map fills in as you go. The run ends when you build a
varde on the true summit, the biggest one you build.

There are no supplies, no combat and no way to fail. Curiosity about the next varde and the unmapped
land is the only pressure. Each run is a new island from a new seed.

## Design targets

The rest of the design serves these numbers. Change one only on purpose, and say so in the PR.

- A run takes roughly 20 to 40 minutes. It is a rough aim, not a requirement.
- An island has 5 to 10 peaks. 3 to 5 of them are contenders, whose heights lie within 10 to 15% of
  the summit's.
- Generating an island takes at most 10 s on the dev machine. If a step pushes it over, profile it
  before moving it to C# or a GDExtension.
- The picture is 960×540 and grows to at most 1280×720 to fill the window at a whole scale.
- The grid is 1024×1024 cells. A cell is one world unit and 10 m, so the island is about 10 km
  across, and the summit stands 100 units high, at 1000 moh. The figure and its walking speed don't
  follow that scale. At 10 m a cell the figure would be 15 m tall and walk at 180 km/h.
- A day lasts 24 real minutes and a run starts at 07:00, so a run reaches the evening and often the
  night.
- Ground details have 20 to 30 sprites per ground material, so the same tuft doesn't show twice on
  one screen.

## Working with the spec

- Nothing here is final. Agents made most of these choices while building the game, and any of them
  can change when another choice gives a better result. The PR that changes how the game behaves
  updates the spec and shows why.
- The spec says what the game does and why. The code says how, and its comments hold the tuning
  values and what was tried before. The spec names a tuning value by its constant, such as
  `Survey.LOOK_SECONDS`, and gives a number only for the design targets above. When a file's header
  comment already describes how a part works, the spec names the file instead of repeating it.
- Each file ends with ideas that were tried or proposed and then rejected, with the reason. Read
  that list before you propose a change in the area.
- Git and the PRs record how a choice came about, so the spec doesn't say what something used to be.
- Wrap prose at 100 characters, so `grep` and `sed -n` return single lines.

## Files

- [docs/spec/play.md](docs/spec/play.md) covers what the player does: seeing and mapping, peaks and
  surveys, the summit, old vardes and notes, day and night, walking and saving.
- [docs/spec/screens.md](docs/spec/screens.md) covers the title screen, the menus, the gamepad, the
  note panel, the map screen, the end screen and the language.
- [docs/spec/look.md](docs/spec/look.md) covers how the island looks: the picture and camera, light,
  terrain, water, fog, the figure, vardes, trees, ground details, wind, particles, glow and the
  font.
- [docs/spec/generator.md](docs/spec/generator.md) covers how the generator builds an island, step
  by step.
- [docs/spec/platforms.md](docs/spec/platforms.md) covers the builds, keeping the web renderer
  alike, and the debug tools.
- [docs/spec/sound.md](docs/spec/sound.md) covers sound made in code.

The main scene is the title screen, `game/title_screen.tscn`, and `game/game.tscn` is the scene for
one run.

Work is tracked in GitHub issues. Each GitHub milestone describes its scope, ideas for after the
milestones carry the `later` label, and values to adjust after playtesting carry `tuning`.
