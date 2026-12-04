# Generator

How the generator builds an island from a seed. [SPEC.md](../../SPEC.md) has the pitch and the
design targets.

## Rules

- The seed decides everything. Each step that draws random numbers gets a generator of its own,
  seeded in a fixed order, so retuning one step leaves the noise of the later steps as it was.
- All data lives in packed arrays the size of the grid, in `IslandData`. The generator holds no
  nodes, so it runs on a background thread behind the loading screen.
- The largest connected land area is the main island. Islets off its coast are scenery the player
  can see but not reach, and the stats, peaks, vardes and points of interest use only the main
  island.
- Generation stays within the time budget in the design targets. The debug view's layers show each
  step's output.

## Steps

The steps are numbered by what they make, and code comments cite these numbers.
`generator/island_generator.gd` runs them in this order: height with its massifs, erosion and crags
(1), moisture (2), material and the main island (3), rivers (4), peaks (5), contenders (6), cliffs,
the landing (6), WaysUp (5), features (5), the route (6) with the old vardes (7), notes (8) and
trees (9).

1. **Height** (`generator/height.gd`, `generator/massifs.gd`, `generator/erosion.gd`). Layered
   noise, pulled down toward the edges so the island sits in the sea, makes the lowland and low
   hills. On it the generator raises `Massifs.MIN_COUNT` to `Massifs.MAX_COUNT` massifs, each a few
   ridges of uplift that branch from one point, inland and apart from each other. The first massif
   placed is the tallest and lands anywhere, so the summit's place doesn't give it away. River
   erosion then cuts the massifs into ranges, with branching valleys, sharp ridges and one clear top
   each. The ridge of each massif that points most toward the island's middle is soft rock, which
   wears down to gentler slopes, so most massifs get a side the player can walk up without anything
   carved. Last, fine ridged noise adds rock ribs to the high ground, and a curve keeps the lowland
   low and scales the summit to exactly 1.0.
2. **Moisture** (`generator/moisture.gd`). A second noise layer.
3. **Material** (`generator/material_lookup.gd`, `generator/main_island.gd`). A table from height
   and moisture gives each cell beach, grass, forest, marsh, rock or snow. Dry peaks stay bare rock,
   so only some high peaks get snow. A patch of snow too small to read as a snowfield takes the
   ground of the band below. A flood fill then marks the main island.
4. **Rivers** (`generator/rivers.gd`). Springs on the main island's high ground each send a river
   downhill, at each step to a random lower neighbor weighted by slope, so the rivers don't run in
   straight lines along the grid. A river that runs into a pit fills it up to the lowest point on
   its rim and runs on, and the filled pit stays flat as a lake. A small pit below sea level that
   land closes off from the sea counts too, and turns into a lake instead of a pool of sea inland. A
   river that meets an earlier one joins it and ends there, so the rivers form branching networks.
   Lakes block the player and rivers don't. Rivers widen downstream with the square root of the
   river cells above them. Every fresh water cell gets its distance to dry land, and every river
   cell a smoothed direction of flow, which the water shader reads.
5. **Peaks and ways up** (`generator/peaks.gd`, `generator/ways_up.gd`, `generator/features.gd`).
   - Peaks are found by prominence, as [play.md](play.md) describes.
   - WaysUp makes sure the player can walk from the start to every peak's top or a cell beside it.
     It searches from the top to the land the start reaches for the path through the lowest walls,
     and raises each cliff cell on that path and its lower neighbors until no step around it is too
     steep. It only raises cells, never to the height of the cell above, so no top moves. It never
     raises a river or lake cell, so water doesn't run uphill. A mend for one peak can cut off
     another, so it checks all the peaks again until a pass raises nothing. Afterwards the generator
     redoes the materials, the peaks and the cliffs from the new heights.
   - Features finds the nameable things the notes refer to, on the final heights: lakes of at least
     a hectare, river forks, coves, and the largest forest on the main island. A cove is sea that
     land wraps round with a narrow enough mouth, and its named cell is the sea cell at its head.
6. **Summit, landing and route** (`generator/contenders.gd`, `generator/landing.gd`,
   `generator/walkability.gd`).
   - The natural highest peak stays the true summit. Each island draws `Contenders.MIN_COUNT` to
     `Contenders.MAX_COUNT` contenders and a band under the summit, and each contender gets a random
     height in the band, a little under the summit at most. The other peaks squeeze under the band,
     keeping their order. A peak's massif is the land above its key saddle, and its heights map as
     saddle + (h - saddle) × k, so rivers still run downhill and lakes stay flat. Two contenders
     never share a massif. The only peaks left in the band are tops on a contender's own massif,
     which read from below as part of that mountain.
   - The cliffs come next, as [play.md](play.md) describes.
   - The landing beach lies far from the summit, at least `Landing.FAR_SHARE` as far as the farthest
     shore, so the walk there is long. The shipwreck lies on the shore cell, and the run starts a
     few cells inland on a cell that reaches at least `Landing.START_REACH` cells.
   - After WaysUp, `Walkability.route()` finds the shortest walk from the start to the summit's top
     with Godot's `AStarGrid2D`, whose corner rule matches `can_step()`.
7. **Old vardes** (`generator/trail.gd`). It marks the summit, a random other contender, and random
   peaks until `Trail.MARKED_SHARE` of them are marked. On the walk from the start to each marked
   top, it puts a varde where the walk climbs past `Trail.FOOT_SHARE` of the top's height for good,
   then one every `Trail.GAP_MIN` to `Trail.GAP_MAX` cells, and the top varde on the last cell
   outside the top's survey zone and read reach, so F never both surveys and reads. Two lines that
   share the lower walk share its vardes. A varde below the top on a forest cell may stand hidden in
   the forest, and any other may have fallen.
8. **Notes** (`generator/notes.gd`). It writes the wreck's note and each top varde's note into
   `IslandData.notes`. A top varde's note is a direction sentence naming the nearest higher peak's
   compass direction, followed by a feature sentence when one lies within `Notes.LANDMARK_REACH` of
   that peak's top: a lake, a river that springs there, a river fork, a cove or the largest forest.
   Lakes and rivers take a smaller or larger noun by size, such as "et tjern" or "et vann" and "en
   bekk" or "ei elv". The feature doesn't have to be in sight. On one island the writer picks
   sentences and kinds of feature it hasn't used yet while any are left, so the notes don't read
   alike. With no feature in reach, the note is the direction alone. The summit's line and the wreck
   pick from notes of their own.
9. **Trees** (`generator/trees.gd`). Spruce grows on part of the forest cells, more or less where a
   clearing noise rises or falls, so the forest has stands and open glades but never a closed canopy
   that hides the ground and the figure. A lone birch stands on a few grass and marsh cells. Above
   the forest's upper edge only mountain birch grows, thinning to none at a tree line that noise
   moves up and down, so it doesn't trace a contour around every massif. No tree grows on beach,
   snow, cliffs, fresh water or the sea, or on the cells the game needs open: every old varde, the
   start, the wreck and each peak's zone. The cells next to a hidden varde nearly always grow a
   spruce, so the varde shows only up close.

## Tried and rejected

- **Shapes stamped on as final heights**, such as cones, carved ways up and terraces. They looked
  like geometry, and so did round domes of uplift, which eroded into cones. The massifs only give
  erosion something to cut.
- **Coarser erosion grids.** The massifs came out as smooth, rounded slopes.
- **A plain power curve for height.** It made the upper slopes too steep to walk.
- **Rivers that always take the steepest step.** They ran in straight lines along the grid's 8
  directions.
- **Filling every pit on the grid first.** It took seconds in GDScript, so rivers fill only the pits
  they find.
- **Carving a whole way up to each peak.** It made straight pathways, so WaysUp mends single steps
  and leaves the rest of the way to the terrain. Counting every cliff cell the same also cut
  straight corridors through the walls.
- **A way up that only reaches the survey zone.** The summit's top could stay walled in, with the
  player able to survey but never climb it.
- **A breadth-first search for the route.** `AStarGrid2D` covers the main island many times faster.
- **One template per kind of feature, picked independently.** Every note on an island read alike.
