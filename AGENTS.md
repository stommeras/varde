# Varde

- Read `SPEC.md`, the index of the design docs, before you change what the game does or how it looks. Read `CODING_STANDARDS.md` before you write or review code.
- Run the tests with `godot --headless -s tests/run.gd`. The full suite takes about 3 minutes, so while you work add `-- test_peaks` to run one file, or set `VARDE_TEST_SEEDS=3`. Run the full suite before you open a PR. In a fresh clone or worktree, run `godot --headless --import` first.
- Look at every visual change. `godot --path . -s debug/shot.gd -- seed=4 cell=summit hour=22 out=/tmp/varde/night.png` saves a frame of a game state, and the comment at the top of `debug/shot.gd` lists its arguments.
- Treat the spec, the ramps, the tuning values and the code as working choices, mostly made by agents. When another choice gives a better result, even one the issue didn't ask for, make it, show the frames, test output or timings in the PR, and update the spec in the same PR. Ask first when the choice changes how the game plays, or when it is a matter of taste that frames can't settle.
- Branch from `origin/main` as `<type>/<short-description>`, commit as Conventional Commits of the same type, and merge through a PR. When a PR finishes an issue, its body says `Closes #<number>`, or `Part of #<number>` for part of one. The PR names anything left for the user to judge by eye.
- Leave version tags to the user, since a pushed tag publishes a release. Suggest a version only when a PR closes the last open issue in a milestone, or fixes a crash, a run that can't be finished or a broken web build in the latest release. `docs/releasing.md` gives the number.
- Godot's editor writes `project.godot` back from memory. Edit the file only while the editor is closed, or ask the user to make the change in the editor.
