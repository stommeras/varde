class_name Trees
## Generator step: which cells grow a tree, and what kind. Spruce fills the forest, birch stands
## alone on grass and marsh, and stunted mountain birch grows on the slopes above the forest up to
## the tree line. Nothing grows on beach, snow, cliffs or fresh water, or on the cells the game needs
## open: the vardes, the landing, the wreck and every peak's top.

enum Kind { SPRUCE, BIRCH, MOUNTAIN_BIRCH }

## Meters above sea level where trees stop growing. A coastal Norwegian tree line lies at 300 to
## 600 m, held down by the wind. At 650, 100 m under the snow line, a bare band shows between the
## last trees and the snow. Lowering it bares more of the mountains' shoulders.
const TREE_LINE_M: float = 650.0
## Meters the tree line wanders up and down with noise, so it doesn't trace a contour around every
## massif. Raising it gives deeper tongues of trees up the slopes.
const TREE_LINE_WOBBLE_M: float = 30.0
## Meters above sea level from which only mountain birch grows. Forest ground ends at 500 m too
## (MaterialLookup.HEIGHT_BANDS), so spruce never meets the tree line.
const MOUNTAIN_M: float = 500.0
## Share of forest cells with a spruce where the clearing noise is at its middle. Raising it widens
## the stands and shrinks the glades. At 0.6 the stands covered most of the forest in a closed canopy
## at zoom 40 to 60, and at 0.35 the forest read as grass with groves on it.
const FOREST_SHARE: float = 0.45
## How far the clearing noise moves the forest's share up or down. Raising it gives thicker stands
## and wider clearings, and above about 1 the clearings become bare.
const CLEARING: float = 0.9
## Highest share of forest cells with a spruce, however thick the stand. Without it the noise pushed
## stands to nearly every cell, and the canopy closed over the ground and the figure. Raising it
## thickens the densest stands.
const STAND_MAX: float = 0.75
## Cycles per cell of the clearing noise and the tree line's. Raising it gives smaller clearings.
const NOISE_FREQUENCY: float = 0.04
## Share of grass cells with a lone birch. Raising it turns open land into parkland.
const GRASS_SHARE: float = 0.02
## Share of marsh cells with a lone birch, a little above grass, since birch likes wet ground.
const MARSH_SHARE: float = 0.03
## Share of cells just above MOUNTAIN_M with a mountain birch, before MOUNTAIN_ROCK cuts it on rock.
## It falls to 0 at the tree line, so the trees thin out on the way up instead of ending along a line.
const MOUNTAIN_SHARE: float = 0.08
## MOUNTAIN_SHARE's factor on bare rock, where mountain birch finds little soil. At 1 the birches
## speckled the grey slopes around the tops like confetti, and at 0 the rock stood bare. Raising it
## puts more birches on rock.
const MOUNTAIN_ROCK: float = 0.3
## Chance that a cell next to a hidden varde grows a spruce, whatever the forest's share there, so
## the varde stands among trees and shows only up close.
const HIDDEN_COVER: float = 0.85
## The grounds a tree can grow on.
const GROUNDS: Array[int] = [Ramps.Terrain.FOREST, Ramps.Terrain.GRASS, Ramps.Terrain.MARSH, Ramps.Terrain.ROCK]

## Fills data.trees and data.tree_kinds. Runs after Trail, so the vardes stand where they will.
static func place(data: IslandData, rng: RandomNumberGenerator) -> void:
	var noise: FastNoiseLite = Height.make_noise(rng, NOISE_FREQUENCY, 2)
	var line_noise: FastNoiseLite = Height.make_noise(rng, NOISE_FREQUENCY / 4.0, 2)
	var open: PackedByteArray = _open_cells(data)
	var cover: PackedByteArray = _hidden_cover(data)
	var size: int = IslandData.SIZE
	var trees := PackedInt32Array()
	var kinds := PackedByteArray()
	var height: PackedFloat32Array = data.height
	var material: PackedByteArray = data.material
	var cliff: PackedByteArray = data.cliff
	var fresh_water: PackedByteArray = data.fresh_water
	for i: int in height.size():
		if height[i] <= 0.0 or open[i] == 1 or cliff[i] == 1 or fresh_water[i] == 1:
			continue
		var ground: int = material[i]
		if ground not in GROUNDS:
			continue
		var x: int = i % size
		var y: int = i / size
		var meters: float = IslandData.meters(height[i])
		# FBM noise rarely leaves -0.5 to 0.5, so doubling it reaches about the full wobble.
		var line: float = TREE_LINE_M + TREE_LINE_WOBBLE_M * 2.0 * line_noise.get_noise_2d(x, y)
		if meters >= line:
			continue
		var kind: Kind
		var chance: float
		if meters >= MOUNTAIN_M:
			kind = Kind.MOUNTAIN_BIRCH
			chance = MOUNTAIN_SHARE * (line - meters) / (line - MOUNTAIN_M)
			if ground == Ramps.Terrain.ROCK:
				chance *= MOUNTAIN_ROCK
		elif cover[i] == 1:
			kind = Kind.SPRUCE
			chance = HIDDEN_COVER
		elif ground == Ramps.Terrain.FOREST:
			kind = Kind.SPRUCE
			chance = minf(FOREST_SHARE + CLEARING * noise.get_noise_2d(x, y), STAND_MAX)
		elif ground == Ramps.Terrain.GRASS:
			kind = Kind.BIRCH
			chance = GRASS_SHARE
		elif ground == Ramps.Terrain.MARSH:
			kind = Kind.BIRCH
			chance = MARSH_SHARE
		else:
			continue
		# One draw per candidate cell, so changing one share doesn't move the trees of the others.
		if rng.randf() < chance:
			trees.append(i)
			kinds.append(kind)
	data.trees = trees
	data.tree_kinds = kinds


## 1 on the cells that stay free of trees: every old varde, the start, the wreck and each peak's
## zone, where the figure walks up and builds.
static func _open_cells(data: IslandData) -> PackedByteArray:
	var open := PackedByteArray()
	open.resize(data.height.size())
	for cell: int in data.vardes:
		open[cell] = 1
	for cell: int in [data.start, data.wreck]:
		if cell >= 0:
			open[cell] = 1
	var reach: int = ceili(Peak.ZONE_RADIUS)
	for peak: Peak in data.peaks:
		var top: Vector2 = IslandData.center(peak.cell)
		for dy: int in range(-reach, reach + 1):
			for dx: int in range(-reach, reach + 1):
				var x: int = peak.cell % IslandData.SIZE + dx
				var y: int = peak.cell / IslandData.SIZE + dy
				if x < 0 or y < 0 or x >= IslandData.SIZE or y >= IslandData.SIZE:
					continue
				var cell: int = IslandData.index(x, y)
				if IslandData.center(cell).distance_to(top) <= Peak.ZONE_RADIUS:
					open[cell] = 1
	return open


## 1 on the 8 cells around each hidden varde.
static func _hidden_cover(data: IslandData) -> PackedByteArray:
	var cover := PackedByteArray()
	cover.resize(data.height.size())
	var size: int = IslandData.SIZE
	for i: int in data.vardes.size():
		if data.varde_kinds[i] != Trail.Kind.HIDDEN:
			continue
		var cell: int = data.vardes[i]
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var x: int = cell % size + dx
				var y: int = cell / size + dy
				if x >= 0 and y >= 0 and x < size and y < size and (dx != 0 or dy != 0):
					cover[IslandData.index(x, y)] = 1
	return cover
