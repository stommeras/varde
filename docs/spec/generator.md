# Generator

What the generator promises about every island. [SPEC.md](../../SPEC.md) has the pitch and the
design targets. Each step's file in `generator/` starts with a comment on how it works.

## Rules

- The seed decides everything. Each step that draws random numbers gets a generator of its own,
  seeded in a fixed order, so retuning one step leaves the noise of the later steps as it was.
- The generator holds no nodes and writes packed arrays into `IslandData`, so it runs on a
  background thread behind the loading screen.
- A loop where no cell depends on another cell's result runs in bands of rows on the engine's worker
  threads (`generator/bands.gd`). A loop that draws random numbers stays on one thread, since the
  order of the draws decides the island.
- The largest connected land area is the main island. Islets off its coast are scenery the player
  can see but not reach, and the stats, peaks, vardes and points of interest use only the main
  island.

## Steps

The steps are numbered by what they make, and code comments cite these numbers: height (1), moisture
(2), material (3), rivers (4), peaks and ways up (5), summit, landing and route (6), old vardes (7),
notes (8) and trees (9). `generator/island_generator.gd` runs them in this order: height with its
massifs, erosion and crags, moisture, material and the main island, peaks, rivers, contenders,
cliffs, the landing, WaysUp, features, the route with the old vardes, notes and trees.

## Guarantees

- **Mountains.** The massifs stand inland and apart, and erosion cuts them into ranges with one
  clear top each. Each massif has a soft ridge toward the island's middle, which wears down to a
  side the player can walk up.
- **The summit.** The first massif placed is the tallest and lands anywhere, so the summit's place
  doesn't give it away. The contenders step (`generator/contenders.gd`) keeps the natural highest
  peak as the summit, rescales the contenders into their band under it, and puts the other peaks
  below the band. It rescales each massif above its saddle, so rivers still run downhill and lakes
  stay flat. Two contenders never share a massif.
- **Ways up.** The player can walk from the start to every peak's top or a cell beside it. Where
  cliffs cut a peak off, WaysUp (`generator/ways_up.gd`) raises the fewest, lowest wall cells it
  can. It never moves a top and never raises water.
- **Water.** Every river runs downhill to the sea or into an earlier river. A river that meets a pit
  fills it as a lake and runs on, so inland water is never a pool of sea. The land falls all the way
  to the coast, so a river that reaches the sea runs into it through a mouth in the beach, not into
  a still pool behind it. A river's water lies level across a bed cut below the ground around it,
  and the bed rises to meet the lake, sea or river it runs into. The banks are cut back so the
  player can walk down them. Rivers widen with the water upstream, and less in a narrow valley
  (`Rivers.FLOOD_RISE`). Lakes block walking and rivers don't. No spring lies within
  `Rivers.SPRING_TOP_CLEARANCE` cells of a peak's top, so no river starts in a zone ring.
- **Snow.** Only massifs reach the snow, and dry peaks stay bare rock, so only some high peaks have
  snow.
- **The landing.** The landing beach lies far from the summit, so the walk there is long. The start
  reaches at least `Landing.START_REACH` cells, so cliffs can't wall it in.
- **The route.** `Walkability.route()` finds the walk from the start to the summit with the same
  step rule as walking, so the generator never promises a way that walking refuses.
- **Old vardes.** The summit and one other contender always get a line. A line's top varde stands
  outside the top's survey zone and read reach, so F never both surveys and reads. Two lines that
  share the lower walk share its vardes. No varde stands in a river that the walk wades.
- **Notes.** A note names a feature only near the higher peak it points to. On one island the writer
  uses each sentence and each kind of feature once while any are left, so the notes don't read
  alike.
- **Trees.** No tree grows on beach, snow, cliffs or water, or on the cells the game needs open: the
  old vardes, the start, the wreck and each peak's zone. A hidden varde stands among spruce, so it
  shows only up close.

## Tried and rejected

- **Shapes stamped on as final heights**, such as cones, carved ways up and terraces. They looked
  like geometry, and so did round domes of uplift, which eroded into cones. The massifs only give
  erosion something to cut.
- **A plain power curve for height.** It made the upper slopes too steep to walk.
- **Rivers that always take the steepest step.** They ran in straight lines along the grid's 8
  directions.
- **Rivers painted on the ground's own height** (#167, #212). They had no bed or banks, and most
  were too shallow to wade, so they read as flat and small beside the figure.
- **Rivers up to 21 cells wide.** Where rivers ran side by side, they drowned the land between them
  and read as a lake.
- **Filling every pit on the grid first.** It took seconds in GDScript, so rivers fill only the pits
  they find.
- **Carving a whole way up to each peak.** It made straight pathways, so WaysUp mends single steps
  and leaves the rest of the way to the terrain. Counting every cliff cell the same also cut
  straight corridors through the walls.
- **A way up that only reaches the survey zone.** The summit's top could stay walled in, with the
  player able to survey but never climb it.
- **One template per kind of feature, picked independently.** Every note on an island read alike.
