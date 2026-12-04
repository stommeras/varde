# Varde

A calm, run-based exploration game made in Godot 4. Each run generates an island, and the player follows a trail of old vardes (cairns) to the one on the true summit while the map fills in. `SPEC.md` holds the design and the plan. Read it before changing gameplay.

## Conventions

- `CODING_STANDARDS.md` holds the code rules that no check enforces. Read it before you write or review code. `tests/test_conventions.gd` and the GDScript warnings that `project.godot` sets to error enforce the rest, and their failure messages say what to fix.
- Nothing is drawn by hand. The generator, shaders and code produce terrain, sprites and effects. Add an image file only when code can't produce it, and say why.
- Generator tests live in `tests/` and run headless with `godot --headless -s tests/run.gd`. The full suite generates 10 islands and takes about 2.5 minutes, so while you work run one file with `-- test_peaks` after the command, or set `VARDE_TEST_SEEDS=3` to check 3 islands. Run the full suite once before you open a PR. On a fresh clone, run `godot --headless --import` once first, so Godot registers the `class_name` classes and imports the translations. A change is done when the tests pass and the project opens without errors.
- Work on a branch named `<type>/<short-description>` (for example `feat/river-tracing`) and merge to `main` through a pull request. Write commit messages as [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `refactor:`, `docs:`, `chore:`), using the same types as the branch names.
- Track work in GitHub issues. Name the issue a PR finishes with `Closes #<number>` in the PR body, or `Part of #<number>` if it finishes only part.

## Workflow

1. Start from an issue. Read it and the parts of `SPEC.md` it touches, then branch from an up-to-date `main`.
2. Treat `SPEC.md`, the ramps, the tuning values and the code as working choices. Agents made most of them, and none is final. When a different choice gives a better result, including one the issue asks for, make it. Show the result in the PR with frames, test output or timings, and update `SPEC.md` in the same PR. Ask first when the choice changes how the game plays, or when the result is a matter of taste that frames can't settle.
3. Run the tests while you work and before you open the PR. CI runs them again on every PR.
4. Look at anything visual before calling it done. `debug/shot.gd` sets up a game state, saves frames and quits, so a look needs no script of its own. Each run takes about 13 s, most of it generating the island.
   ```
   godot --path . -s debug/shot.gd -- seed=4 cell=summit hour=22 zoom=80 turn=1 out=/tmp/varde/night.png
   ```
   The comment at the top of `debug/shot.gd` lists every argument, among them `god=1`, `glow=<x>`, `pad=playstation` and `screen=pause|map|title|end`. To compare values side by side, run it once per value and join the frames with ImageMagick. PIL isn't installed.
   ```
   for g in 0 1 2; do godot --path . -s debug/shot.gd -- seed=4 hour=22 glow=$g out=/tmp/varde/glow_$g.png; done
   magick montage -label '%t' /tmp/varde/glow_{0,1,2}.png -tile 3x1 -geometry +4+4 /tmp/varde/glow.png
   ```
   Read the frames and put the image path or a description in the PR. When the tool can't set the state you need, add an argument to it.
5. Open the PR with what changed, what you checked, and anything left for the user to judge, such as how a tuning value looks.

## Releases

A version tag like `v0.4.0` builds the Linux, Windows and web builds and puts the new web build on varde.tommeras.no. The version is the game's, so a change to the landing page in `site/` deploys when it merges to `main`, without a tag. `docs/releasing.md` has the steps and the version scheme. Releases are outward-facing, so never push a tag yourself. Tell the user when one is due and give the version:

- When a PR closes the last open issue in a milestone, suggest `v0.<milestone>.0`.
- When a fix lands for a crash, a run that can't be finished, or a broken web build in the latest release, suggest the next patch version.
- Don't suggest a release for other changes. They wait for the next milestone.

## Gotchas

- A typed `const` dictionary of `PackedColorArray` values loads wrong colors, and `PackedColorArray(...)` isn't a constant expression. Use a `static var`.
- Godot rewrites `project.godot` while the editor is open. Change project settings in the editor, not in the file, unless the editor is closed.
