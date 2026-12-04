# Play

What the player does on the island, and the rules behind it. [SPEC.md](../../SPEC.md) has the pitch
and the design targets.

## Seeing

The player sees a radius around them, and higher terrain blocks the view. The radius grows in a
straight line with the ground's height, from `LineOfSight.SEA_RADIUS` at sea level to
`LineOfSight.SUMMIT_RADIUS` on the summit, so every hill climbed widens the view and choosing which
hill to climb is the main exploration decision.

- The eye sits `LineOfSight.EYE_HEIGHT` above the ground, well over the figure's head, so the player
  sees down past a cliff's edge from a step back. At the figure's own height they had to stand at
  the very edge, which felt wrong from a camera that looks down.
- The cells within `LineOfSight.NEAR_RADIUS` always count as seen. From a rounded top the rays pass
  over the slope just below it, and the player stood in fog.
- The sea counts as seen too, so the fog can cover the unknown sea.
- Seen land stays seen and never fades back into fog. A run opens with the land around the start
  already clear.
- Line of sight doesn't depend on the camera, so turning it changes nothing.
- At night the walking radius shrinks to `LineOfSight.NIGHT_SCALE` of itself. See Day and night.

Each cell is either unknown or seen. Walking marks what the player sees, and a survey marks a wide
circle. The map screen draws seen land with its coast, rivers, outlines and contour lines (see
[screens.md](screens.md)).

## Peaks and surveying

A peak is a top on the main island that stands at least `Peaks.MIN_HEIGHT` of the summit's height
and rises `Peaks.MIN_PROMINENCE` of it above the saddle to any higher top. The peaks stand on the
massifs the generator raises, and only massifs reach the snow. The player can walk from the start to
every peak's top, or to a cell beside it.

- Each peak has a survey zone of radius `Peak.ZONE_RADIUS` around its top. Within
  `Survey.MARKER_REACH` of an unsurveyed top, a ring floats over the zone's edge so the player can
  find the top (see [look.md](look.md)).
- Standing in the zone shows "[F] Kartlegg toppen". F walks the figure along steps it can take to a
  cell beside the top, and the survey plays from there, so a survey started at the zone's edge
  doesn't happen below the top.
- A survey marks every cell within the walking view radius, `Survey.REACH_SCALE` times it, whether a
  ridge hides the cell or not, so it adds the valleys and slopes that ridges hide from the top.
- The camera pulls out to `Survey.SURVEY_ZOOM` and turns once around, clockwise, in four quarter
  turns, so the player sees the fog clear on every side of the peak. The figure faces away from the
  camera and turns with it, so it looks out over each side as the camera shows it. Q and E do
  nothing during a survey.
- Meanwhile the fog clears in a ring that spreads from the peak. Then the figure turns to the top
  and stacks a varde as the camera comes back.
- Each peak can be surveyed once. The player's varde marks a surveyed peak in the world and on the
  map, and has no other effect. It stands on the top cell. Where the figure has to stand on the top
  itself, the varde goes up a cell away.

## The summit

The summit is hard to find. The generator rescales the contenders into a band just under the summit,
and only some of them reach snow. From below the player can't tell which contender is highest. The
smaller peaks and hills stay well under the band. Cliffs and ridges block the direct way up, so the
player has to find a pass, a ridge or a valley that leads there.

- No varde stands on the summit's top. The summit's line of old vardes ends just below it, and
  building the varde on the top is the player's reward for finding it.
- The summit's zone ring is gold instead of white, and nothing else on the island is gold. The
  falling birch leaves are a paler yellow-green, so they don't pass for it. Like every ring, it
  shows only within `Survey.MARKER_REACH` of the top, so the summit stands apart only up close.
- In the summit's zone the prompt reads "[F] Fullfør turen", so a player who expects a normal survey
  sees that this one ends the run. The first F changes it to "Trykk igjen for å avslutte", and the
  second ends the run. Leaving the zone resets it.
- The second press records the run's stats, counting the summit's varde. The figure walks up beside
  the top and builds a varde `Varde.SUMMIT_SCALE` times the size of the others, more slowly than on
  a peak, while a survey plays from there.
- Then the camera pulls out to `Survey.END_ZOOM` and pans from the summit to the middle of the grid.
  It scales the view by the same factor every second, so the pull-out keeps one pace, and the pan
  keeps pace with the zoom.
- The fog clears for show in a circle that grows with the zoom, so its edge stays near the screen's
  edge. Once the camera stops, the circle widens past the grid's farthest corner, and the whole
  island holds on screen. Then the game fades to the darkest sea blue and goes to the end screen.
- The reveal works like god mode and marks nothing, so the stats and the player's map show only what
  they mapped themselves.

## Old vardes and notes

Old vardes mark the way up about half the peaks, `Trail.MARKED_SHARE`, with a line from the foot of
each mountain to just below its top. They don't lead across the island. The summit and at least one
other contender always have a line, so a marked way up doesn't give the summit away.

- A line starts where the walk to the top climbs past `Trail.FOOT_SHARE` of the top's height for
  good. Its vardes stand `Trail.GAP_MIN` to `Trail.GAP_MAX` cells apart, so the next one stands in
  sight, as on a real marked way. Lowlands and beaches have none.
- Some vardes in a line have fallen over or stand hidden in forest, which grows at the foot of the
  lines. The top varde of each line always stands.
- Only the top varde of each line has a note. It names the direction of the nearest peak that stands
  higher, and a feature beside that peak, such as the lake at its foot or the river that runs off
  it. On the summit's line it says that the climb is nearly over and no mountain on the island
  stands higher. The hint comes only after the climb, so it rewards climbing without steering the
  walk there.
- The summit's top varde stands just below the summit, outside its survey zone, so its note can't
  speak as if from the top.
- Compass words in notes are true directions, so they match the north-up map whichever way the
  camera faces.
- The run starts beside a shipwreck on the landing beach. The wreck holds the first note, which says
  the crew saw old vardes up the mountains inland, with no direction. The wreck is the only point of
  interest on the island.
- Old vardes and the wreck stay hidden until the player sees their cell, and show as the fog over
  them thins, so they never give away land under the fog.
- Within `Trail.READ_REACH` of a varde or `Landing.READ_REACH` of the wreck, "[F] Les" opens its
  note in a panel over the game, and the world keeps running. F or Escape closes it, and so does
  walking `Reading.CLOSE_MARGIN` past the reach, so the note doesn't follow the player across the
  island. The run starts inside the wreck's reach, so the prompt shows as the run opens.
- A varde counts as found once the player comes within its reach. The map screen shows the vardes
  found and the notes read, where the player can read the notes again. It marks only the vardes
  found, even in surveyed land, since a survey that showed every marked way up would take away
  finding them.

## Day and night

A day runs on the clock in `world/sun.gd`, with dawn, day, dusk and night, and a run starts in the
morning. There is no clock on screen.

- The clock stops only while the game is paused. It runs on the map screen, during surveys and while
  a varde goes up. It stops at the second F on the summit, so the ending plays in the light the run
  ended in.
- Halfway through dusk the figure takes out an oil lamp by itself, and halfway through dawn it puts
  it away. Around each swap the lamp's light fades in or out, and the walking view shrinks to half
  or grows back. Climbing still pays off at night, and land already seen stays seen.
- A survey reaches its full radius at night.
- The map screen keeps its look at night. A run that ends at night plays its reveal in the dark,
  with the lamp a warm point on the summit.

## Walking

The player moves freely, and the grid checks every step. There are no physics shapes for terrain.
`Walkability.can_step()` is the one rule, and the generator's route to the summit uses it too, so
the generator never promises a way that walking refuses and the player can never walk into a valley
with no way out.

- The sea and lakes block. Rivers can be waded.
- Deep water slows the player. Up to `Walkability.SHALLOW_CELLS` from the bank they walk at full
  speed, and deeper in the speed eases down to `Walkability.WADE_SPEED`. A stream never slows the
  player, and a wide river slows them gradually toward its middle. The figure sinks to about its
  waist in the deepest water.
- Cliffs are cells. A land cell with a step to a neighbor steeper than `Walkability.WALK_DEGREES` is
  cliff, both cells of the step, so a wall is about two cells thick. The player can't step onto a
  cliff, and the terrain shader draws the same grid, so a cell that looks like a wall blocks and
  nothing else does.
- Only real walls stay cliffs. The generator keeps the cliff cells near a step steeper than
  `Walkability.WALL_DEGREES` and clears the crags further off, which walled the high ground into
  dead ends the player only found by walking into them. It also clears small cliff patches, fills
  small pockets that cliffs wall in, and opens gaps between two cliff corners that looked passable
  but weren't.
- A diagonal step needs both cells beside it open, so the player can't slip between two cliff
  corners.
- The player walks `Player.SPEED` cells per second in 8 directions, with diagonals as fast as
  straight lines, and eases into and out of a stop. A move into a step the check refuses keeps only
  its east-west or north-south part, so the player slides along walls.
- Forest and marsh walk at full speed.
- The run starts on the landing beach on a cell that reaches at least `Landing.START_REACH` cells,
  so a cove walled in by cliffs can't trap the player. From there the player can reach nearly all of
  the main island's open land.

## Saving

One run is saved at a time, in `user://run.save` (`game/run_save.gd`), which the web build keeps in
IndexedDB. The seed rebuilds the island, so the save holds only what the player did on it: what they
know of each cell, the clock, where they stand and face, the vardes they built, the old vardes found
and notes read, the way walked, and the camera's turn and zoom step. A save is a few KB.

- The game saves when the player quits with "Lagre og avslutt", closes the window or leaves the tab,
  after each note opened and each survey, and every `Game.SAVE_SECONDS`, since a browser tab can
  close without warning.
- A survey under way isn't saved, so the player surveys that peak again.
- A continued run opens with the fog over known land already cleared.
- Building the varde on the summit deletes the save, and so does starting a new island.
- The game ignores a save whose peak or old varde count no longer matches the island its seed
  builds, so a generator change doesn't put the player's vardes on the wrong peaks.

## Tried and rejected

- **Seeing tall land from further away.** The camera looks down, so a peak looks tall only once the
  player is on it, and the extra land showed on the map but hardly on screen.
- **A separate "surveyed" level of knowledge** that added the contour lines. It looked the same as
  seen land in the world, and on the map the difference didn't read.
- **A survey that reaches twice the walking view.** One survey marked about half the main island, so
  the first peak gave most of the map away.
- **A survey that marks only what the top can see.** The valleys behind the ridges around a peak
  stayed fogged inside the survey's circle.
- **A smooth survey spin.** Between quarter turns the camera is off its pixel grid, and the dither
  and the edges shimmer.
- **Clouds.** A cap on half the contenders (#121) and one flat layer across the contender band
  (#139) both read from the top-down camera as terrain that hadn't rendered in, not as weather.
- **A trail of vardes from the beach to the summit.** The player followed it instead of exploring. A
  trail from peak to peak kept leading to peaks that aren't the summit, until the player stopped
  trusting it.
- **An old varde on the summit's top**, with no varde of the player's own. Building the last varde
  is the reward.
- **A note that opens by itself** as the player walks past. It broke their stride.
- **Rivers that block walking.** The player had to detour round a spring every hundred cells or so
  along the coast.
- **Slower walking in forest and marsh.** They cover large areas, and the map is blank until the
  player sees them, so a penalty stretched the run without giving a route choice.
- **Tall, sheer cliffs** that block the direct way up a contender (#145). PR #162 tried one-cell
  drops, separate wall meshes and tiered bands of steeper walls, and none fit the smooth, rounded
  look. Steep crags stay the steepest terrain, and there are no invisible walls.
