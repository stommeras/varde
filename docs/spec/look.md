# Look

How the island looks. [SPEC.md](../../SPEC.md) has the pitch and the design targets.

The style is detailed pixel art, with individual pixels everywhere, textured materials, per-pixel
lighting, glow and movement. Code makes all of it, and nothing is drawn by hand.

## Rules every visual follows

- Every pixel is a step of a color ramp, and light snaps to the steps with ordered dithering instead
  of blending. Each material, such as sand, grass, forest, rock, snow or water, has a ramp of 4 to 6
  colors. All ramps live in `world/ramps.gd`.
- The shaders ignore the light's own color. `Sun` passes a tint and the light's strength as global
  shader parameters, and each shader multiplies its ramp step by the tint and steps between two
  tints with the dither. The tint covers the terrain, water, foam, fog, ridge lines, ground details,
  the figure, the vardes, the trees and the particles. The zone rings and the map stay untinted.
- Every ramp step stays at or under full brightness. Only light sources and glints go past it, so
  only they bloom (see Glow).
- Noise moves the borders between materials, so the logic grid never shows.
- Things appear only once the fog over their cell has cleared, so nothing gives away land under the
  fog.

## Picture and camera

The world is 3D, drawn as pixel art. A terrain mesh built from the height map draws into a
low-resolution picture, which scales up by a whole number to the window. The player moves in 2D on
the grid, and the terrain rises and falls under them.

- `game/game_window.gd` picks the picture's size. It takes the smallest whole scale that keeps the
  picture within 1280×720, unless that would show less than 960×540, and grows the picture past
  960×540 to fill the window. Common screens such as 720p, 1080p, 1440p and 4K show no bars. A
  bigger picture shows more of the island, not finer pixels, since the camera's zoom counts cells
  over 540 pixels of height. The menus, the map sheet and the particles follow the picture's size.
- A window between those sizes leaves bars around the game, and the game fills them with the darkest
  sea step, so the sea seems to run on past the frame. The web page sizes its canvas to the picture
  at a whole scale instead, with its sea background around it. In fullscreen the browser stretches
  the canvas, so there the bars stay black.
- The camera is orthographic, so every pixel is the same size at any distance and no tilt shows
  peaks in the distance. It starts facing north and looks down at `GameCamera.TILT_DEGREES` from
  vertical.
- Q and E turn it a quarter turn left or right over `GameCamera.TURN_SECONDS`, eased, so the player
  sees the world turn and keeps their bearings. Q turns it clockwise seen from above, so the world
  swings left on screen. The camera rests only on whole quarters, where it lines up with its pixel
  grid. The walking keys follow the camera, so up always walks away from it.
- The zoom is the cells of flat ground from the top to the bottom of the 540-pixel picture. The
  mouse wheel or + and - step it through `GameCamera.STEPS`, and each step has its own tilt in
  `GameCamera.TILTS`. Close in, the camera tips toward the horizon so slopes read as tall walls. Far
  out it looks down toward a map, which suits reading the fog's edge. A run opens at
  `GameCamera.ZOOM` and keeps the chosen step for the rest of the run.
- The camera follows the player's height with a lag, `Player.CAMERA_LAG`, so the figure rises on
  screen while it climbs and sinks while it descends.
- The camera and the figure snap to the same pixel grid, so the figure moves on screen only in whole
  pixels, and only while the camera catches up on its height.
- The terrain is drawn in chunks, which the renderer skips off screen. Further out, a pixel covers
  two cells or more and the chunks draw a coarser level of detail. The level follows the zoom, so
  all chunks on screen draw at the same level and meet without cracks.

## Light

One directional light is the sun by day and the moon by night (`world/sun.gd`). Both cross the sky
from east to west in a half circle over the south, kept off the horizon, where the shadows grew long
enough to cover most of the view.

- Halfway through dusk and dawn the light swaps between sun and moon. It fades out before the swap
  and back in after it, so no one sees the shadows jump.
- The tint steps through warm at dawn, white by day, orange at dusk and dark blue at night, from
  `Ramps.LIGHT`. Every material still reads apart at night without the lamp, close in and fully
  zoomed out.
- A cast shadow is one ramp step darker than a face turned away from the sun. Under a low sun, flat
  ground gets little more light than the shade side, and without the extra step its shadows barely
  show.
- The terrain casts its shadow from a second copy of its mesh, pushed away from the sun, so gentle
  slopes don't shade themselves in cell-sized triangles and the figure's shadow stays on its feet.
- The title backdrop and the game icon stand still in daylight, at `Backdrop.HOUR` and the icon's
  own hour.

**The lamp.** At night the figure holds a lantern out in front in its right hand (`player/lamp.gd`),
with a glowing glass, a few embers and a real light whose strength and position flicker. The shaders
snap its light to the three warm steps of `Ramps.LAMP`, added to the moonlight, so the pool reads as
rings of lantern light that thin out into the night. The arm sways only a little with each step,
since a lamp swinging at the side made the pool lurch.

- Vardes, the wreck and the trees cast the lamp's shadow. The ground and the figure cast none, since
  the figure's legs cut wedges across the pool and the ground, lit at a grazing angle, shadowed
  itself in boxes.

## Reading the terrain

Height and overlap are hard to read from shading alone, since two ridges in the same light run
together into one grey mass. Two cues help.

- Land, but not the sea or its foam, gains one ramp step from sea level to the summit, so high land
  reads lighter than a valley in the same light.
- A pass over the finished frame draws a 1-pixel line in the cliff ramp's darkest step wherever a
  pixel lies much nearer than a neighbor, which traces each ridge that stands in front of farther
  land (`world/ridge_lines.gdshader`). It draws only where the terrain draws no fog, since the fog
  hides the shape of the land under it. The ground details and the figure get no line.

**Cliffs** draw exactly the cells the player can't stand on, from the generator's cliff grid (see
[play.md](play.md)). A cliff pixel uses its own ramp, `CLIFF`, in rock's hue and darker than
walkable rock at every step, so a wall reads apart from rock the player can climb, also in shadow.
Noise moves the cliff's edge a little, so it doesn't run in straight steps along the grid.

## Water

The sea is part of the terrain mesh, flat at sea level, and gets its color from its depth. Shallow
water reaches the light end of the water ramp and the open sea its darkest step.

- Thin ripple crests, one step lighter, drift across the whole sea and the lakes.
- Bands of foam roll in toward the coast and thin out farther out, and an unbroken line of foam runs
  along the coast. The shader measures the distance to the coast from the depth and the slope of the
  sea floor, so a wide, flat shallow keeps its foam at the shore. Foam has its own ramp and shades
  with the sun like the land.
- Rivers and lakes darken from the bank toward the middle, so a wide river's channel reads as deep
  and a stream stays light.
- On rivers the crests run downstream as streaks along the flow, so a river reads as moving water.
  Rivers keep the slope's shading and run over cliffs as waterfalls, and lakes are flat.

## Fog

Unknown land and sea lie under a dithered fog, and when the player sees them, the fog clears over
about a second.

- The fog is a solid layer at the land's real height and depth. It hides what lies behind it, and a
  fogged peak shows its outline. The camera looks down, so an outline gives little away.
- The fog takes the land's light and shade in the `FOG` ramp, grey with a little of the sea's blue,
  but no shadow falls on it. The shading shows the shape of unknown land as grey slopes, with no
  material, water or details. Lit evenly, a fogged mountain close in front of the player filled the
  screen as a shapeless grey wall.
- The land under the fog still casts its shadows on known land, so every shadow there has a source
  on screen.
- Fog covers unknown sea too. Without it, the edge of the fog would trace the island's coast.
- Noise moves the fog's light up and down in patches that drift slowly. Each fog pixel samples the
  noise where its view ray meets the sea, so the patches neither run down slopes nor slide across
  the screen when the camera turns.
- The fog's edge averages several samples around each cell, so it is round and fills single cells
  the line of sight left out, with a narrow dither.
- The title backdrop shows its island with no fog.

## The figure

The figure is a 3D model that code builds from spheres, capsules and boxes (`player/figure.gd`),
drawn in the same low-resolution picture as the terrain. It has a round head with eyes and hair
painted by the shader, a beanie set high and to the back so the face shows from above, a red coat, a
pack, and arms and legs that swing from the shoulders and hips and bend at the elbows and knees.

- Its shader snaps light to the figure ramps with the terrain's dithering, but dithers only near the
  middle of the gap between two steps, since a full dither turned the coat into a checkerboard. It
  takes the sun's light and casts a real shadow.
- It faces the nearest of 8 directions. The body bobs and leans forward with each step, scaled by
  the share of full speed, so the figure settles as it stops.
- Each foot lands on the ground under it. The hip and knee bend to reach it, so on a slope the
  uphill knee bends and the body drops for the downhill foot.
- Terrain in front hides it. Where terrain, a tree or a ground detail hides part of the figure, that
  part draws as a flat silhouette in the coat's lightest red, so the player can tell standing behind
  a crest from standing in front of it. A part hidden behind another part of the figure draws
  nothing.
- In deep water the figure sinks and the terrain hides its legs, and the silhouette skips everything
  below the water's surface.

## Vardes and the wreck

- The player's varde is a neat cone of clean grey flattened, faceted stones in six layers, a little
  shorter than the figure, lit by the figure's shader in a stone ramp (`player/varde.gd`). Its shape
  comes from the peak's cell, so a peak always gets the same varde. The summit's varde is
  `Varde.SUMMIT_SCALE` times the size.
- An old varde is a broad, lumpy stack of rough stones of uneven size that barely tapers and leans a
  little (`player/old_varde.gd`). About half its stones are grey with lichen and half overgrown with
  moss, so it differs from the player's vardes. A fallen one is a stump with its other stones strewn
  on the ground to one side. A hidden one is shorter and almost all moss.
- The wreck is an old boat driven ashore bow first and heeled over, with bare ribs at the stern and
  a broken mast (`player/wreck.gd`). It is lit by the figure's shader in a ramp of weathered brown
  wood and doesn't block walking.
- A survey zone's ring floats over the zone's edge, lifted over the highest ground along it, and
  bobs (`player/zone_ring.gd`). It is light in the middle and dark at the edges, so it shows against
  snow and rock, and its light middle pulses and blooms. It dithers in and out. The summit's ring is
  gold.

## Trees

Trees are small 3D meshes that code builds from cones, cylinders and rough balls
(`world/island_trees.gd`), lit like the figure by `world/tree.gdshader` in the `NEEDLES`, `BARK`,
`LEAVES` and `BIRCH_BARK` ramps.

- Spruce is three or four cones over a short trunk, about twice the figure's height. Birch is a
  white trunk under a loose crown of balls. Mountain birch is two or three thin, crooked stems with
  a few small balls, low and spread out, and shrinks toward the tree line.
- Each kind has `IslandTrees.VARIANTS` variants, and a hash of the island's seed gives every tree
  its variant, its place in its cell, a turn, a lean and a size.
- Trees cast and take sun shadows and take the day's tint. They don't block line of sight or
  walking.
- A tree shows once the fog under its cell is half clear, at the same time as the vardes, and
  dithers in. A tree under the fog casts no shadow on known land.
- As the camera pulls back, the trees dither out between `IslandTrees.FADE_FROM` and
  `IslandTrees.FADE_TO`, where a spruce is a couple of pixels across. The title backdrop's zoom
  keeps its trees.
- Trees sway with the wind, more in a gust.

## Ground details

Ground details stand on the land, so walking shows the ground passing and their bases show where it
lies: tufts, flowers, stones, shrubs, reeds, pebbles and driftwood. Code draws
`GroundDetails.VARIANTS` sprites per ground material at startup, at one texel to a screen pixel.

- The details shader decides on the GPU, for every cell, whether a detail stands there, which sprite
  it shows and where, from a hash of the cell and the island seed. Noise gathers them into clumps
  with bare ground between. The CPU places none of them, so generation takes no longer.
- Grass, forest and marsh hold the most, rock and the beach fewer, and snow almost none. Details
  skip water and cliffs.
- A sprite's pixels hold a ramp and a step offset instead of a color, so a detail takes the sun, the
  shade side and cast shadows like the terrain. Details cast no shadows of their own.
- Details show only once the fog has cleared from under them.

## Wind and particles

**Wind.** A wind blows over the island (`world/wind.gd`). Its direction wanders slowly around a west
wind, as on the Norwegian coast. Gusts come in spells, so a stormy spell gusts every few seconds and
a calm one can go minutes without a gust. Two global shader parameters, `wind_direction` and
`wind_gust`, carry it to every shader, so the trees, the particles and the lamp's embers lean the
same way at the same time.

**Particles.** `world/ambient.gd` adds the air over the island. Each kind is one emitter that
follows the camera and spawns its particles only on cells of its own ground that the fog has fully
cleared from, so a lone birch drops a leaf now and then while a snowfield streams. A particle that
drifts over fog dies. Particles draw unshaded, one ramp step times the light's tint, so they darken
at night and warm at dusk like the ground.

- Wind lines are long, thin ribbons of a light foam step that drift over any ground in a gust, along
  a wavy path whose bends stay fixed on the ground while the line slides along them. There are none
  in calm air.
- Yellowed birch leaves fall from birches and mountain birches and flutter across the wind, more in
  a gust. Spruce drops nothing.
- Snow lifts off snow cells and streams downwind in strong gusts.
- Spray jumps from the sea near land, more in a gust.
- Fireflies glow for a moment every few seconds over marsh and fresh water at dusk and night, and
  skip the tint so they glow against the blue night.
- Seed fluff drifts over grass by day.

## Glow

Glow (`world/glow.gd`) blooms the few bright things on the island and nothing else. A light source
draws its ramp color far past full brightness: the lamp's glass and embers and the fireflies. Glints
and the survey ring's pulse go past it by less. The halo is the one place a color outside the ramps
shows, and it is computed at 960×540, so it is a few pixels wide and scales up in whole pixels.

- The sun or moon catches 2 by 2 pixel squares on the water's ripple crests and on sunlit snow,
  which flash one by one, more when the camera looks toward the light.
- Glow is faint by day and full at night, so the lamp and fireflies carry the night while glints
  stay faint at noon.

## Font

All UI text uses Pixel Operator (CC0, `fonts/LICENSE.txt`), the default font in `game/theme.tres`,
drawn without antialiasing at 960×540 so it scales up with the rest of the picture. At its size of
16, a font pixel is a game pixel, the same as the terrain and the figure. The title is at 80, five
game pixels to a font pixel.

The landing page uses Literata, a serif made for reading on screens, with the title in bold italic.
A pixel font in the page's paragraphs was tiring to read, and the backdrop already ties the page to
the game.

## Tried and rejected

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
- **Billboard trees.** Every other upright thing is a lit mesh that casts a sun shadow, and a card
  facing the camera would cast a flat strip or none.
- **A sprite figure.** A billboard of 10×16 pixels had single-pixel arms and legs. A 2D sprite drawn
  from a skeleton was sharper but flat, and would need its own views for each camera angle.
- **Birds and mist.** From the camera's 45°, birds would read as specks among the other specks, and
  mist as fog that hasn't cleared, as the clouds did.
- **Straight or wriggling wind lines.** Straight streaks read as scratches on the screen, and short
  lines with their own ripple wriggled like tails.
- **Birch leaves in the trees' own green.** They vanished against grass.
