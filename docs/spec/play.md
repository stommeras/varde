# Play

What the player does on the island, and the rules behind it. [SPEC.md](../../SPEC.md) has the pitch
and the design targets.

## Seeing

The player sees a radius around them, and higher terrain blocks the view
(`player/line_of_sight.gd`). The radius grows with the ground's height, from
`LineOfSight.SEA_RADIUS` at sea level to `LineOfSight.SUMMIT_RADIUS` on the summit, so every hill
climbed widens the view and choosing which hill to climb is the main exploration decision.

- The eye sits well above the figure's head, so the player sees down past a cliff's edge from a step
  back, and the ground close around them always counts as seen.
- Seen land and sea stay seen and never fade back into fog. A run opens with the land around the
  start already clear.
- At night the walking radius shrinks to half. See Day and night.

Each cell is either unknown or seen. Walking marks what the player sees, and a survey marks a wide
circle. The map screen draws seen land (see [screens.md](screens.md)).

## Peaks and surveying

A peak is a top on the main island that stands at least `Peaks.MIN_HEIGHT` of the summit's height
and rises `Peaks.MIN_PROMINENCE` of it above the saddle to any higher top. The player can walk from
the start to every peak's top, or to a cell beside it.

- Near an unsurveyed top, a ring floats over the edge of its survey zone, so the player can find the
  top. Standing in the zone shows "[F] Kartlegg toppen".
- F walks the figure up beside the top, so the survey always happens on the top. It marks every cell
  within the walking view radius, whether a ridge hides it or not, so it adds the valleys and slopes
  that ridges hide from the top.
- During the survey (`player/survey.gd`) the camera pulls out and turns once around in four quarter
  turns, with the figure looking out over each side, while the fog clears in a ring that spreads
  from the peak. Then the figure stacks a varde on the top as the camera comes back.
- Each peak can be surveyed once. The player's varde marks a surveyed peak in the world and on the
  map, and has no other effect.

## The summit

The summit is hard to find. The contenders stand in a band just under it, and only some of them
reach snow, so from below the player can't tell which is highest. Cliffs and ridges block the direct
way up, so the player has to find a pass, a ridge or a valley that leads there.

- No varde stands on the summit's top. The summit's line of old vardes ends just below it, and
  building the varde on the top is the player's reward for finding it.
- The summit's zone ring is gold instead of white, and nothing else on the island is gold. Like
  every ring it shows only near the top, so the summit stands apart only up close.
- In the summit's zone the prompt reads "[F] Fullfør turen", so a player who expects a normal survey
  sees that this one ends the run. The first F asks the player to press again, and the second ends
  the run. Leaving the zone resets it.
- The second press records the run's stats. The figure builds a varde bigger than the others while a
  survey plays from the top. Then the camera pulls out at an even pace to nearly the whole island
  while the fog clears for show around it, the island holds on screen, and the game fades to the end
  screen.
- The reveal marks nothing, so the stats and the player's map show only what they mapped themselves.

## Old vardes and notes

Old vardes mark the way up about half the peaks, with a line from the foot of each mountain to just
below its top (`generator/trail.gd`). They don't lead across the island. The summit and at least one
other contender always have a line, so a marked way up doesn't give the summit away.

- Each varde in a line stands in sight of the next, as on a real marked way. Lowlands and beaches
  have none.
- Some vardes have fallen over or stand hidden in the forest at the foot of the lines. The top varde
  of each line always stands.
- Only the top varde of each line has a note. It names the direction of the nearest peak that stands
  higher, and a feature beside that peak, such as the lake at its foot or the river that runs off
  it. On the summit's line it says that no mountain on the island stands higher. The hint comes only
  after the climb, so it rewards climbing without steering the walk there.
- The summit's top varde stands outside its survey zone, so its note can't speak as if from the top.
- Compass words in notes are true directions, so they match the north-up map whichever way the
  camera faces.
- The run starts beside a shipwreck on the landing beach, the only point of interest on the island.
  Its note says the crew saw old vardes up the mountains inland, with no direction.
- Near a varde with a note or the wreck, "[F] Les" opens the note in a panel, and the world keeps
  running. F or Escape closes it, and so does walking away. A note never opens by itself.
- A varde counts as found once the player comes near it, with no key to press. A small card,
  "Gammel varde funnet", slides in at the top left (`player/found_card.gd`) and leaves by itself
  while the player walks on. A second find while it is out slides it away and in again. A continued
  run doesn't announce its old finds.
- The map marks only the vardes found, even in surveyed land, since a survey that showed every
  marked way up would take away finding them. The player can read notes again from the map.

## Day and night

A day runs on the clock in `world/sun.gd`, and a run starts in the morning. There is no clock on
screen.

- The clock stops only while the game is paused. It runs on the map screen and during surveys, and
  stops at the second F on the summit, so the ending plays in the light the run ended in.
- Halfway through dusk the figure takes out an oil lamp by itself, and halfway through dawn it puts
  it away. At night the walking view shrinks to half, but climbing still pays off and a survey
  reaches its full radius.
- The map screen keeps its look at night. A run that ends at night plays its reveal in the dark,
  with the lamp a warm point on the summit.

## Walking

The player moves freely, and the grid checks every step. `Walkability.can_step()` is the one rule,
and the generator's route to the summit uses it too, so the player can never walk into a valley with
no way out.

- The sea and lakes block. Rivers can be waded, and deep water slows the player gradually toward a
  wide river's middle, while a stream never slows them.
- Forest and marsh walk at full speed.
- Cliffs are cells. A step between neighbors steeper than `Walkability.WALK_DEGREES` makes both
  cells cliff, and the terrain draws the same grid, so a cell that looks like a wall blocks and
  nothing else does. The generator keeps only real walls and clears the crags around them, which
  walled the high ground into dead ends the player only found by walking into them.
- A diagonal step needs both cells beside it open, so the player can't slip between two cliff
  corners.
- A move into a blocked step keeps its part along the other axis, so the player slides along walls.

## Sprinting

Sprinting crosses known land faster. A stamina bar (`player/stamina.gd`) limits it, and running out
only drops the player back to a walk, so it adds no way to fail.

- Shift sprints while held. L3 on a gamepad toggles a sprint on until the player stops or the bar
  runs dry, since holding a stick down is tiring. L3 pressed while standing starts the sprint with
  the first step.
- A sprint moves at `Player.SPRINT` times walking speed and stacks on wading, so a sprint through a
  deep river is still slower than one on land. The figure leans further into a sprint.
- The bar drains only while the player moves at a sprint, so pushing into a wall costs nothing. A
  full bar lasts `Stamina.SECONDS`, and it refills in `Stamina.REFILL_SECONDS`, starting
  `Stamina.REFILL_DELAY` after the sprint ends, while the player walks or stands.
- An empty bar ends the sprint. Sprinting again takes a fresh press, and any stamina at all is
  enough, so a press on a sliver of refill gives a short sprint.
- A survey, a note, the map and the pause menu each end a sprint. The bar keeps refilling while the
  map or a note is open, since the run goes on behind them, and stops while the game is paused.
- The bar (`player/stamina_bar.gd`) is a small strip of snow white, the prompts' color, in an ink
  outline, just under the feet. It shows only while the bar isn't full and fades out
  `StaminaBar.LINGER_SECONDS` after it fills.
- Stamina isn't saved, so a continued run starts with a full bar.

## Hopping

Space, or A on a gamepad, makes the figure do a small hop (`player/hop.gd`). It is only for the look
of it, so walking doesn't feel stuck to the ground. The hop moves nothing on the grid, and
`Walkability.can_step()` stays the one rule, so a hop clears no cliff and crosses no river faster.

- The figure squats and leaves the ground at a fixed speed upward. Gravity pulls it back, and it
  lands where its feet meet the ground. On flat ground it rises `Hop.HEIGHT` and is in the air for
  `Hop.AIR_SECONDS`. The arc is in world height, so a hop uphill lands sooner and one downhill stays
  in the air longer. Ground that rises past the feet carries them up. Holding the key doesn't raise
  the hop, and it hops once.
- Walking, steering and sprinting carry on in the air. A hop costs no stamina and ends no sprint.
- A new hop starts once the feet are on the ground. A press in the air counts for
  `Hop.BUFFER_SECONDS`, and hops again if the figure lands in that time, so a press a few frames
  early still counts.
- The player can hop at night and in water, but not during a survey or a walk the game makes, and
  not with the map or a note open. A survey started mid-hop starts at once, and the arc finishes by
  itself.

## Saving

One run is saved at a time (`game/run_save.gd`). The seed rebuilds the island, so the save holds
only what the player did on it. The game saves on quitting, closing the window or leaving the tab,
after each note and survey, and every `Game.SAVE_SECONDS`, since a browser tab can close without
warning. A survey under way isn't saved. Building the varde on the summit or starting a new island
deletes the save. The save holds a hash of the island's ground and old vardes
(`RunSave.fingerprint()`), and it is ignored when the island its seed builds no longer matches, so a
generator change ends the saved run instead of putting the player and their finds in wrong places.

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
- **A hop at a fixed height above the ground under the feet**, on a fixed arc. It floated level up
  and down slopes, as if the figure carried the ground along, so the hop now arcs in world height.
