# Look

How the island looks. [SPEC.md](../../SPEC.md) has the pitch and the design targets. Each file named
here starts with a comment on how it draws its part.

The style is detailed pixel art, with individual pixels everywhere, textured materials, per-pixel
lighting, glow and movement. Code makes all of it, and nothing is drawn by hand.

## Rules every visual follows

- Every pixel is a step of a color ramp, and light snaps to the steps with ordered dithering instead
  of blending. Each material has a ramp of 4 to 6 colors, and all ramps live in `world/ramps.gd`.
- The shaders ignore the light's own color. They multiply each ramp step by a tint that `Sun` sets
  and step between two tints with the dither. Everything in the world takes the tint except the zone
  rings and the map.
- Every ramp step stays at or under full brightness. Only light sources and glints go past it, so
  only they bloom.
- Noise moves the borders between materials, so the logic grid never shows.
- Upright things, such as the figure, the vardes, the wreck and the trees, are lit 3D meshes that
  cast sun shadows.
- Things on the island appear only once the fog over their cell clears, so nothing gives away land
  under the fog.

## Picture and camera

- The world is 3D, drawn by an orthographic camera into a low-resolution picture that scales up by a
  whole number to the window (`game/game_window.gd`). A bigger window shows more of the island, not
  finer pixels. Bars around the picture take the darkest sea step, so the sea seems to run on past
  the frame.
- The camera turns only in quarter turns (`world/game_camera.gd`) and rests only on whole quarters,
  where it lines up with its pixel grid. The turn is eased, so the player sees the world turn and
  keeps their bearings. The walking keys follow the camera, so up always walks away from it.
- Each zoom step in `GameCamera.STEPS` has its own tilt in `GameCamera.TILTS`. Close in, the camera
  tips toward the horizon so slopes read as tall walls. Far out it looks down toward a map, which
  suits reading the fog's edge.
- The camera trails the player's height, so the figure rises on screen while it climbs and sinks
  while it descends.
- The camera and the figure snap to the same pixel grid, so the figure moves on screen only in whole
  pixels.

## Light

- One light is the sun by day and the moon by night (`world/sun.gd`). Both cross the sky in a half
  circle over the south, kept off the horizon, where the shadows grew long enough to cover most of
  the view. The light fades out and back in around each swap, so no one sees the shadows jump.
- The tint is warm at dawn, white by day, orange at dusk and dark blue at night. Every material
  still reads apart at night without the lamp.
- A cast shadow is one ramp step darker than a face turned away from the sun, so shadows show on
  flat ground under a low sun.
- At night the figure's lamp (`player/lamp.gd`) lights a pool in the warm steps of `Ramps.LAMP`,
  added to the moonlight, that thins out into the night. Vardes, the wreck and the trees cast its
  shadow. The ground and the figure cast none.

## Reading the terrain

Height and overlap are hard to read from shading alone, since two ridges in the same light run
together into one grey mass. Two cues help.

- Land gains one ramp step from sea level to the summit, so high land reads lighter than a valley in
  the same light.
- A dark 1-pixel line traces each ridge that stands in front of farther land
  (`world/ridge_lines.gdshader`). It doesn't draw on fog, since the fog hides the shape of the land
  under it.

Cliffs draw exactly the cells the player can't stand on, from the same grid that walking checks (see
[play.md](play.md)). They use their own ramp, `CLIFF`, darker than walkable rock at every step, so a
wall reads apart from rock the player can climb, also in shadow. A darker `CLIFF` made a cliff patch on
gentle ground read as a hole.

## Water

- The sea is flat at sea level and gets its color from its depth. Ripple crests drift across the sea
  and the lakes, and bands of foam roll in toward the coast.
- Rivers and lakes darken from the bank toward the middle, so a wide river reads as deep and a
  stream stays light. On rivers the crests streak downstream, so a river reads as moving water.
  Rivers run over cliffs as waterfalls, and lakes are flat.
- A darker strip of ground lines rivers and lakes, as wet earth cut by the water. The banks are too
  low to shade much on their own, and without it the water reads as painted on the ground.
- A river's dark middle fades to the light shallows at the coast, so a wide mouth doesn't end in a
  hard edge.
- A river's current runs on into the sea past its mouth, `Rivers.PLUME_CELLS` cells, and the surf
  thins out where it runs, so the coast's foam doesn't close the mouth and the river doesn't look
  dammed.

## Fog

Unknown land and sea lie under a dithered fog, which clears over about a second when the player sees
them.

- The fog is a solid layer at the land's real height and depth. It hides what lies behind it, and a
  fogged peak shows only its outline, which gives little away from a camera that looks down.
- The fog takes the land's light and shade in the `FOG` ramp, so unknown land shows its shape as
  grey slopes, with no material, water or details. No shadow falls on the fog, but the land under it
  casts shadows on known land, so every shadow there has a source on screen.
- Fog covers unknown sea too. Without it, the edge of the fog would trace the island's coast.
- The title backdrop shows its island with no fog.

## The figure, vardes and trees

- The figure (`player/figure.gd`) wears a beanie, a red coat and a pack. Its feet land on the ground
  under them, so it stands on slopes. Where terrain, a tree or a ground detail hides part of it,
  that part draws as a flat silhouette in the coat's lightest red, so the player can tell standing
  behind a crest from standing in front of it.
- A hop lifts only the figure, so the camera stays on the ground and the figure rises on screen. It
  squats with its boots on the ground before it leaves and as it lands. While it rises it swings its
  arms up by its head and tucks the leading knee (`Figure.JUMP_ARMS`, `Figure.TUCK`). Past the top it
  spreads its arms out to the sides and reaches down with its legs (`Figure.FALL_ARMS`,
  `Figure.FALL_REACH`). The arms don't swing with the walk in the air. Landing kicks up a puff of specks (`player/puff.gd`) in a light step of the ground's ramp, or
  of foam where the player wades. The specks draw with the ambient particles' shader, so they take
  the light's tint and dither out as they fall.
- The player's varde (`player/varde.gd`) is a neat cone of clean grey stones, and a peak always gets
  the same one. The summit's varde is `Varde.SUMMIT_SCALE` times the size. An old varde
  (`player/old_varde.gd`) is a broad, lumpy, leaning stack of rough stones with lichen and moss, so
  it reads apart from the player's. A fallen one is a stump with its stones strewn beside it, and a
  hidden one is short and almost all moss.
- The wreck (`player/wreck.gd`) is an old boat in weathered brown wood, so it doesn't read as a
  rock.
- A zone ring floats over a survey zone's edge, light in the middle and dark at the edges, so it
  shows against snow and rock. Its middle pulses and blooms. The summit's ring is gold.
- Trees (`world/island_trees.gd`) are spruce in the forest, lone birches on grass and marsh, and
  mountain birch above the forest, sparser on bare rock (`Trees.MOUNTAIN_ROCK`). A spruce stands
  about 3.4 figures tall (`IslandTrees.HEIGHT`), so the forest towers over the player, and the
  stands leave glades between them so the ground and the figure still show. Once half the fog over a
  tree has cleared, it grows up from the ground over `grow_seconds` in `world/tree.gdshader`, and its
  shadow grows with it. They sway with the wind and don't block line of sight or walking. As the
  camera pulls far back they dither out, where a spruce would be a couple of pixels across.
- Ground details (`world/ground_details.gd`) are tufts, flowers, stones, shrubs, reeds, pebbles and
  driftwood, so walking shows the ground passing. The GPU places them from a hash of the cell, so
  generation takes no longer. They take light through the ramps like the terrain, cast no shadows,
  and skip water and cliffs.

## Wind, particles and glow

- The wind (`world/wind.gd`) wanders around a west wind, as on the Norwegian coast, and gusts in
  stormy and calm spells. The gusts are patches about 70 units wide in a pattern that the wind
  blows across the island at 6 units a second, so a gust crosses the walking view in about 11
  seconds. The trees bow and the wind lines run in a patch that sweeps over the screen, and the
  sound swells as it reaches the figure. When a gust struck the whole island at once, nothing on
  screen read as a gust passing. A gust replayed from the island's middle with a lag along the
  heading stalled or ran backward far from the middle whenever the wind turned. The drifting
  pattern passes every point at the same speed. Global shader parameters carry the heading, the
  pattern and how far it has drifted to every shader, so the trees, particles, embers and sound
  agree.
- Particles (`world/ambient.gd`) spawn only on cells of their own ground that the fog has cleared
  from, so a lone birch drops a leaf now and then while a snowfield streams. They are wind lines in
  gusts, falling birch leaves, snow blown off the peaks, sea spray, fireflies at night and seed
  fluff by day.
- Wind lines are short streaks that come only where a gust is passing. Each one grows behind its
  head to at most 5 units, about 65 pixels at zoom 40, and its tail catches up with the head in its
  last half second, so it streaks past instead of fading. A full gust sends lines at 5.25 to 8.75
  units a second, each at its own speed, against the figure's walk of 5. At 1.75 units a second
  the lines looked like drifting smoke. A line bows to one side by up to 4 pixels, in a curve that
  grows with its length. A wave pinned to the ground reshaped as a line slid along it and read as
  the line jumping between shapes. A line keeps 0.6 to 1.2 units above the ground and drapes over
  it along its length, so it climbs a slope and arches over a ridge. A flat line slid level until
  the ground pushed its head up, and looked like it floated up the mountain.
- Water glints thin out with the square of the zoom past the farthest game step, so the sea keeps
  as many glints per cell on the title screen as in play. A flat sea under an orthographic camera
  glints evenly instead of in a sun path, so the share stays low enough not to read as stars.
- Glow (`world/glow.gd`) blooms only what passes full brightness: the lamp, the fireflies, glints on
  water and snow, and the zone ring's pulse. The halo is the one place a color outside the ramps
  shows. It is computed at the base resolution, so it scales up in whole pixels. Glow is faint by
  day and full at night. The lamp's halo keeps its size on screen at every zoom. Closer in, the
  glass glows dimmer by how much wider it gets on screen. Further out than `Lamp.GLOW_ZOOM`, the
  lantern and its embers grow so the glass never shrinks below the pixels it has there.

## Font

All UI text uses Pixel Operator (CC0, `fonts/LICENSE.txt`), drawn without antialiasing at the base
resolution, so at size 16 a font pixel is a game pixel. The title is at 80, five game pixels to a
font pixel. The landing page uses Literata, a serif made for reading on screens, since a pixel font
in its paragraphs was tiring to read.

## Tried and rejected

- **A hop that lifts the figure along the camera's up instead of straight up**, to keep the ridge
  lines off its head at the top of the arc. The ground behind the head lies as far back either way,
  so the head still drew its outline.
- **Noise texture on cliffs.** Noise that moved the light up to 2.5 steps, a third of a cell across,
  looked like a low-resolution bitmap stretched over the mesh at zoom 40. Sparse 1-pixel flecks on
  the screen's pixel grid read as static.

- **Other pixel fonts.** Pixelify Sans has a pixel of 1/11 of an em, so its pixels didn't match the
  art at any usable size, and its notched corners made B read as G and 5 as S. m6x11 and monogram
  looked too quirky. Godot's default, Open Sans, drew smooth letters among the pixels.
- **A fixed north-facing camera.** It hid all the ground around the player on the north side of a
  massif, and north-facing walls never showed.
- **A tilt the player sets apart from the zoom.** It would leave the player hunting for the angle
  that works.
- **Zooming past the farthest step.** The figure shrinks below about 6×12 pixels.
- **A resolution setting.** In fullscreen the monitor fixes the size, and in the browser the page
  does.
- **Non-integer scaling or a fixed 960×540.** Scaling by 2.67 made pixels of uneven size, and a
  fixed picture left wide bars on 1440p.
- **Black or a lighter sea step for the bars.** Black read as a frame around a picture, and the
  lighter step as a border against the title screen's dark edges.
- **A dithered hole in the terrain around the figure, or a camera that moves to look past terrain.**
  The silhouette shows the player through any terrain, so a hole only removed land the player needed
  to see. A moving camera would leave its pixel grid and fight Q and E.
- **Cliffs drawn per pixel from the slope.** They disagreed with walking, which checks steps between
  cells, so cells drew as cliff where the player could walk and open where they couldn't.
- **Other cliff ramps.** Rock one step darker matched a cast shadow on rock. A blue slate ramp read
  like the fog, and a warm brown one like earth.
- **Strata and streaks on cliffs.** Strata broke into dark blotches on mountainsides, and streaks
  didn't show in the cliff's dark steps.
- **Fog over flat land, or fog drawn behind known land.** Land that rose from sea level when seen
  looked like a strange dream. Fog behind known land let known land and objects show through a
  fogged mountain, and the mountain's shadow fell with nothing on screen casting it.
- **Ground details on thinning fog.** Sharp sprites on the fog looked pasted on.
- **Spruce twice the figure's height.** The forest read as bushes. Taller trees at the same density
  closed the canopy over the ground, so the stands thinned as the trees grew.
- **Billboard trees.** Every other upright thing is a lit mesh that casts a sun shadow, and a card
  facing the camera would cast a flat strip or none.
- **Trees that dither in as the fog clears.** Half-drawn trees were dark checkerboards, and their
  shadows were checkered too.
- **A sprite figure.** A billboard of 10×16 pixels had single-pixel arms and legs. A 2D sprite drawn
  from a skeleton was sharper but flat, and would need its own views for each camera angle.
- **Birds and mist.** From the camera's 45°, birds would read as specks among the other specks, and
  mist as fog that hasn't cleared, as the clouds did.
- **Both knees tucked through the whole hop**, with the arms still swinging with the walk. The legs
  read as hanging straight and the arms as walking in the air, so the hop has a jump pose and a fall
  pose.
