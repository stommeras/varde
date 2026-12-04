# Screens

The menus, the screens around a run, and how the player controls the game. [SPEC.md](../../SPEC.md)
has the pitch and the design targets.

## Menus

All menus share one look from `game/paper_ui.gd`: a card of map paper with an ink border and a hard
ink shadow, like the web build's loading card, so the buttons read the same over sea, sand or snow.
The key to press next is marker red with paper text, and the others are darker paper with ink text.
The least likely choice is a smaller key in the light stone gray of the varde stones.

**Title screen.** It shows "Ny øy", "Innstillinger" and "Avslutt", which closes the game. When a run
is saved, "Fortsett å utforske" stands above them as the red key and continues it. The web build
hides "Avslutt", since a page can't close its own tab.

- "Ny øy" swaps the buttons for a new-island card with "Frø" and a seed field that reads "Tilfeldig"
  while empty, "Utforsk" as the red key, and "Tilbake". "Utforsk" holds the focus, so A or Enter
  twice starts a random island, and Enter in the seed field starts the run too. "Tilbake", Escape or
  B goes back.
- When a run is saved, the card reads a warning that the island being explored will be lost, and
  "Utforsk" is the confirmation. Two deliberate presses past a warning are enough.
- An empty seed field gives a random seed under `IslandLoader.RANDOM_SEEDS`, short enough to read
  off the screen and type back in. A number is the seed itself, and any other text is hashed into
  one.
- Behind the menu, the island from seed "varde" pans by far out (`game/backdrop.gd`). The view
  starts toward the edge of the land, heads in toward the middle, and turns back in a slow arc
  whenever it drifts out past the land. A still image, `game/backdrop.png`, shows from the first
  frame while the island generates on a thread, and then fades out over the live island at the same
  spot, so the water starts to move.
- `godot -s game/render_backdrop.gd` renders the still, and `godot -s game/render_icon.gd` renders
  the game icon, `icon.png`, which shows the player's varde on the same island's summit. Render both
  again after a change to the generator or the look, or the still won't match the live island when
  it fades.

**Loading.** While the run's island generates, the backdrop stays on screen under a veil of dark
sea, with "Kartlegger øya", a progress bar and the name of the running step.

**Settings.** "Innstillinger" opens the same submenu from the title screen and the pause menu
(`game/settings_menu.gd`), in place of the buttons on the card, so the player can set the volume
before a run. It holds a "Fullskjerm" checkbox, "Lyd" with the volume as an ink groove that fills
marker red, and "Tilbake" as the red key.

- The checkbox follows the window, so F11 pressed while the submenu is open ticks or clears it. A
  gamepad has no F11, and a couch player needs a way into fullscreen. The web build hides the
  checkbox, since a browser enters fullscreen only on a key press or a click.
- "Tilbake", Escape or B goes back with the focus on "Innstillinger". Start in the pause menu's
  submenu resumes the run.

**Pause menu.** Escape or Start pauses the run behind "Fortsett", "Innstillinger" and "Lagre og
avslutt". "Lagre og avslutt" saves the run and goes back to the title screen. The controls stand on
both sides of the buttons, movement on the left and the rest on the right, each next to its keys
drawn as pixel keyboard keys (`game/key_cap.gd`). Zoom shows a pixel mouse wheel before the + and -
keys. WASD and the arrow keys keep their keyboard shape. The menu shows the letters of a US layout.

- The focus ring on the first button shows only after the player tabs or uses the arrow keys, here
  and on the title screen.
- The pause menu shows the run's seed, such as "Frø: 482913", small in the bottom-left corner, so a
  player can share an island or name it in a bug report. A release build shows its version, such as
  "v0.4.0", small in the bottom-right corner of the title screen and the pause menu. A local build
  shows no version.

**Prompts.** A prompt, such as "[F] Kartlegg toppen" or "[F] Les", stands in snow-white text with a
dark outline at the bottom of the screen and fades in and out. It draws its key, F or the bottom
face button, before the text.

**Note panel.** A note opens on map paper with ink text near the top of the screen, so the figure
stays in view.

## Controls

WASD or the arrow keys walk, relative to the camera. Q and E turn the camera, F surveys a peak or
reads a note, and the mouse wheel or + and - zoom. M or Tab opens the map, where dragging pans and
the mouse wheel or + and - zoom the map instead. Escape pauses, and F11 toggles fullscreen. Tests
check that every key and button the pause menu shows is bound to its action.

**Gamepad.** The game plays with a gamepad in every build, including the web build, where Godot
reads the pad through the browser.

- The left stick walks at the stick's tilt, and the D-pad walks at full speed.
- The bumpers turn the camera a quarter turn, and so does a flick of the right stick, where players
  of 3D games look for the camera. `game/gamepad.gd` turns a stick or trigger push into a single
  press.
- The right trigger zooms in and the left one out.
- A, the bottom face button, surveys and reads. View or Back opens the map, and Start pauses.
- B closes the map, a note and the pause menu, and does nothing in the run, so it can't pause by
  accident. Start closes the map and a note as Escape does, so the pause menu never opens over them.
- On the map the right stick pans the sheet and the triggers zoom it.
- The menus move their focus with the D-pad or the left stick and press with A. The seed field takes
  text, so a gamepad player leaves it empty for a random island. The list of read notes on the map
  still needs the mouse.
- While the player uses a gamepad, the pause menu and the prompts draw gamepad buttons instead of
  keys (`game/pad_button.gd`), and the next key press or mouse click switches back. The pad's name
  picks a family for the labels: A on Xbox, Steam Deck and unknown pads, a drawn cross on
  PlayStation, and B on Nintendo, where Back and Start show a minus and a plus. Bumpers and triggers
  show L and R on every pad, drawn as a pill and an arch.
- The F11 row in the controls list hides while the player uses a gamepad.
- There is no rumble, and god mode stays on the keyboard.

## Map screen

The map is ink on aged paper at one pixel per cell, drawn by `map/map.gdshader`. It opens as a
square sheet most of the screen's height, with the run going on behind it on both sides, so the
player can walk with the map open.

- M or Tab opens and closes it, and Escape closes it too.
- The sheet keeps the player in its middle until the player drags it. It zooms between the zoom that
  fits the whole island and `MapScreen.ZOOMS` screen pixels per cell. It keeps its zoom between
  closing and reopening within a run, and each run opens it at 1 pixel per cell. North is always up.
- A red dot marks the player, with a pointer on its edge the way the figure faces and a faint red
  wedge toward where the camera looks.
- A small ink cairn marks each varde the player built, and a smaller hollow cairn each old varde the
  player found, so the player's own vardes stand out among a line of old ones.
- A dashed red line follows the last `WalkedPath.RECENT_CELLS` cells the player walked, under the
  dot, and fades toward its old end, so the player can see which ridges and valleys they already
  tried. A cap on distance keeps the line as long whether the player hurried or stood still. Walks
  the game makes, such as up to a top before a survey, count as walking. The line shows only on the
  map, where the player plans routes.
- A paper sheet to the right lists the notes read, in the order read, as "Skipsloggen" and "Lapp 1",
  "Lapp 2" and so on. A click on one shows its text under the list and a red ring around its cell on
  the map, and another click hides it. The sheet stays hidden until the player has read a note.
- Unknown cells are blank paper with stained pixels and yellowed edges. Seen land is a lighter paper
  washed toward the middle step of its ground's ramp, so known land reads apart from unknown. The
  coast is in ink, rivers and lakes in blue ink, and forest and snow get faint dotted outlines. Seen
  sea gets a pale wash, so the coast reads from both sides.
- Seen land has contour lines, one pixel wide, with every fifth line in dark ink. On steep cliffs
  the lines merge into solid ink.
- The map redraws while it is open whenever the player learns new cells, since walking adds coast
  and rivers too.
- The paper and inks are the `MAP` ramps in `world/ramps.gd`.

## End screen

The end screen reads "Du nådde toppen" at the top, and the run pauses under it.

- The player's map stands next to the real island. Both crop to a square around the main island with
  a margin of sea, since the whole grid is mostly open sea.
- The player's map is the map screen's ink on paper, with its cairns for the vardes the player built
  and the old vardes found, over the whole run's walked path in red dashes without the fade. The
  real island is drawn the way god mode shows it, with a red cairn on the summit's varde.
- Beside the maps stand the share of land cells the player saw in whole percent, how many vardes
  they built, how many old vardes they found out of the island's, such as "2 av 20", and the seed.
  The summit's height isn't shown, since every summit stands at 1000 moh.
- "Lagre kartet" saves the player's map at one pixel per cell, cropped the same way, as
  `varde-<seed>.png`. The web build hands it to the browser as a download. The desktop builds write
  it to the pictures folder, or to the user data folder where there is none, and show the file name
  with the folder below it.
- "Til startskjermen" goes back to the title screen.

## Language

All in-game text is in Norwegian bokmål. Godot's translation system carries the UI text in
`locale/strings.csv`, so English can come later as one more column.

The notes are generated, and Norwegian and English need different grammar, such as definite endings
("elva") and gendered words ("en elv", "et vann"). So the note templates live in one `ConfigFile`
per language, such as `notes/nb.cfg`. Each noun lists its indefinite and definite forms, each
feature type has a list of sentences with `{placeholder}` slots, a list of direction sentences goes
in front of them, and directions are 8 compass words. Adding English means a new template file, not
a change to the generator. A test checks that every template loads as a string, because `ConfigFile`
turns a malformed value into `null` without an error.

Notes use common nouns, such as "vannet" and "elva". Generated place names are a `later` idea.

## Tried and rejected

- **The seed field among the title screen's keys.** A gamepad player had to pass it on the way down
  the buttons.
- **A third press, "Ny øy likevel", to confirm deleting a saved run.** Two deliberate presses past a
  warning are enough.
- **Fullscreen and volume as pause menu buttons.** There was no way to set the volume before a run.
- **Buttons the backdrop shows through.** They were hard to read over bright land.
- **A full 32-bit random seed.** It had up to 10 digits, too many to read off the screen and type
  back in.
- **A face button drawn as four dots with the bottom one red.** It read as the D-pad pressing down.
- **Rumble.** Nothing in a calm walk calls for it.
- **Dots for the walked path.** At 1 pixel per cell they looked faint and broken.
- **Contour lines twice as dense, with wide index lines.** The massifs' sides turned into solid
  bands of ink.
- **Plain paper for seen land on the map.** Known land was hard to tell from the unknown around it.
