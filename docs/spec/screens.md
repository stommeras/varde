# Screens

The menus, the screens around a run, and how the player controls the game. [SPEC.md](../../SPEC.md)
has the pitch and the design targets. Each file named here starts with a comment on how its screen
works.

## Menus

All menus share one look from `game/paper_ui.gd`: a card of map paper with an ink border and a hard
ink shadow, so the buttons read the same over sea, sand or snow. The key to press next is marker
red, the others are darker paper, and the least likely choice is a smaller key in stone gray.

- **Title screen** (`game/title_screen.gd`). It shows "Ny øy", "Innstillinger" and "Avslutt", with
  "Fortsett å utforske" above them as the red key when a run is saved. "Ny øy" opens a card with a
  seed field and "Start ny øy", which holds the focus, so two presses start a random island. With a
  saved run, the card warns that the run will be lost, and "Start ny øy" is the confirmation. The web
  build hides "Avslutt", since a page can't close its own tab.
- **Seeds.** An empty field gives a random seed under `IslandLoader.RANDOM_SEEDS`, short enough to
  read off the screen and type back in. A number is the seed itself, and any other text is hashed
  into one.
- **Backdrop.** The island from seed "varde" pans behind the menu (`game/backdrop.gd`), and a still
  of it, `game/backdrop.png`, shows while it generates. The web build shows only the still, so its
  water doesn't move, because the live island blocked the browser for seconds and slowed the
  player's own island. `godot -s game/render_backdrop.gd` renders
  the still and `godot -s game/render_icon.gd` the game icon. Render both again after a change to
  the generator or the look, or the still won't match the live island when it fades.
- **Settings** (`game/settings_menu.gd`). The title screen and the pause menu open the same submenu,
  so the player can set the volume before a run. It holds a fullscreen checkbox, since a gamepad has
  no F11, and the volume. The web build hides the checkbox, since a browser enters fullscreen only
  on a key press or a click.
- **Pause menu** (`game/pause_menu.gd`). Escape or Start pauses the run behind "Fortsett",
  "Innstillinger" and "Lagre og avslutt", which saves the run and goes back to the title screen. The
  controls stand on both sides of the buttons, drawn as keys or as the buttons of the pad in use.
  The run's seed shows in one corner and a release build's version in the other, so a player can
  name both in a bug report.
- **Prompts and notes.** A prompt, such as "[F] Kartlegg toppen", stands at the bottom of the screen
  with its key drawn before the text. A note opens on map paper near the top of the screen, so the
  figure stays in view.

## Controls

WASD or the arrow keys walk, relative to the camera, Shift sprints while held and Space hops. Q and
E turn the camera, F surveys or reads, M or Tab opens the map, Escape pauses and F11 toggles
fullscreen. The mouse wheel, + and - or Page Up and Page Down zoom, in the run and on the map. Tests
check that every key and button the pause menu shows is bound to its action.

Each notch of a mouse wheel zooms one step. A touchpad sends many small wheel events for one swipe,
so while they keep coming the zoom steps once every `WheelSteps.REPEAT_MSEC` (`game/wheel_steps.gd`).

In the browser's fullscreen, `game/web_shell.html` claims Escape, so it pauses or closes the map or
a note as it does in a window. Holding Escape leaves fullscreen. In a browser that can't give the key
away, Escape leaves fullscreen and the page passes the press on to the game as well.

The game plays with a gamepad in every build, including the web build.

- The left stick walks at its tilt, and the D-pad at full speed. L3 toggles a sprint.
- The bumpers turn the camera a quarter turn, and so does a flick of the right stick, where players
  of 3D games look for the camera. The triggers zoom.
- A, the bottom face button, hops, where players of 3D games look for jump. Y, the top face button,
  surveys and reads. View or Back opens the map, and Start pauses.
- B closes the map, a note and the pause menu, and does nothing in the run, so it can't pause by
  accident. Start closes the map and a note as Escape does, so the pause menu never opens over them.
- On the map the right stick pans and the triggers zoom. Up and down on the D-pad move through the
  read notes and stop at the ends, so the D-pad doesn't walk while the map is open. The left stick
  still does.
- The seed field takes text, so a gamepad player leaves it empty for a random island.
- While the player uses a gamepad, prompts and the controls list draw the buttons with the labels
  the pad prints (`game/pad_button.gd`).
- God mode stays on the keyboard.

## Map screen

The map (`map/map_screen.gd`) is ink on aged paper. It opens as a sheet with the run
going on behind it on both sides, so the player can walk with it open.

- North is always up. The sheet follows the player until they drag it, and keeps its zoom within a
  run.
- A red dot marks the player, with a pointer the way the figure faces and a faint wedge toward where
  the camera looks.
- A cairn marks each varde the player built, and a smaller hollow one each old varde they found, so
  their own stand out among a line of old ones.
- A small hull with a leaning mast marks the shipwreck. The run starts beside it, so the map marks
  it from the start, though the player's dot covers it until they walk away or zoom in.
- A dashed red line shows the last stretch the player walked, so they can see which ridges and
  valleys they already tried. It shows only on the map, where the player plans routes.
- Beside the sheet stands how many old vardes the player has found. It leaves out how many the
  island has, since that would tell how many are left. Only the end screen gives the total.
- A list beside the sheet holds the notes read, and a click shows one again with a ring around its
  cell. A gamepad moves through the list with the D-pad, drawn before the list's heading. The shown
  note's title turns red.
- Unknown land is blank paper. Seen land is washed toward its ground's color, with the coast, rivers
  and lakes in ink and contour lines, so known land reads apart from unknown.
- The lines are smooth curves cut at whole pixels, and they stay thin at every zoom
  (`map/map.gdshader`).

## End screen

The end screen (`game/end_screen.gd`) reads "Du nådde toppen". The player's map stands next to the
real island, both cropped to the main island. Beside them stand the share of the island the player
saw, the vardes they built, the old vardes they found out of the island's, and the seed. The
summit's height isn't shown, since every summit stands at 1000 moh. "Lagre kartet" saves the
player's map as `varde-<seed>.png`, without the red line of the walk, which only the screen shows.
"Til startskjermen" goes back to the title screen.

## Language

All in-game text is in Norwegian bokmål. The UI text lives in `locale/strings.csv`, so English can
come later as one more column.

The notes are generated, and Norwegian and English need different grammar, such as definite endings
and gendered words. So the note templates live in one file per language, such as `notes/nb.cfg`,
with each noun's forms and lists of sentences with slots. Adding English means a new template file,
not a change to the generator. Notes use common nouns, such as "vannet" and "elva". Generated place
names are a `later` idea.

## Tried and rejected

- **The map at one pixel per cell.** Zoomed in, each cell grew to a block, and cliffs filled in as
  solid ink.
- **Map lines with blended edges.** They looked blurry next to the game's pixel art.
- **The seed field among the title screen's keys.** A gamepad player had to pass it on the way down
  the buttons.
- **A third press, "Ny øy likevel", to confirm deleting a saved run.** Two deliberate presses past a
  warning are enough.
- **Fullscreen and volume as pause menu buttons.** There was no way to set the volume before a run.
- **Buttons the backdrop shows through.** They were hard to read over bright land.
- **A full 32-bit random seed.** It had up to 10 digits, too many to read off the screen and type
  back in.
- **Rumble.** Nothing in a calm walk calls for it.
