# Coding standards

These are the rules for Varde code that no check enforces. Read them before you write or review code. `tests/test_conventions.gd` and the GDScript warnings that `project.godot` sets to error enforce the rest, so a review can skip those.

## Language

Write code in GDScript. Use C# or a GDExtension only for a step that GDScript makes too slow, and say in the PR which step and how slow.

## Generator

- The same seed must always give the same island. Pass a seeded `RandomNumberGenerator` or a seed value down through the generator. The test catches calls to the global random functions, but not a `RandomNumberGenerator` left unseeded or seeded from the clock.
- `generator/` takes a seed and returns `IslandData`, so it runs in tests and on a background thread. Keep nodes and scenes out of it. The test catches a script that extends a node, but not code that creates or loads one.

## Art

Nothing is drawn by hand. The generator, shaders and code produce terrain, sprites and effects. Add an image file only when code can't produce it, and say why in the PR.

## Colors

Every color comes from the ramps in `world/ramps.gd`. When the look needs a new color, add it to a ramp or change a ramp, so shaders and scripts never hold a color of their own. Glow is the one exception. Its halo blends colors that are in no ramp, but it starts from a ramp color pushed past full brightness by `glow_source` or `glow_glint` (`world/glow.gd`), or by `Lamp.GLOW` for the lamp's glass and embers.

The test catches color literals in `.gd` files only. In a shader, a `vec3` or `vec4` used as a color must come from a uniform or a global that a script sets from a ramp.

## Text

All in-game text is in Norwegian bokmål. UI text goes through `tr()` with a key, and the key lives in `locale/strings.csv`, never as a literal in a script or scene. Varde note templates live in one file per language, such as `notes/nb.cfg`.

The test catches a literal assigned to `text`, `tooltip_text`, `placeholder_text` or `title`. It misses a literal passed as an argument or built with a format string.

## Comments

Comment the why, not the what. Delete a comment that restates the code.

Write a comment when it does one of these:

- It says what raising or lowering a tuning constant does.
- It explains non-obvious math, such as a shader trick or a step of the erosion.
- It explains a workaround for a Godot quirk and names the quirk.

A `##` doc comment is not required. Give a class or function one only when its name and signature leave out something a caller needs, such as units, a valid range or a side effect.
