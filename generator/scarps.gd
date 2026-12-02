class_name Scarps
## Generator step 6, after the contenders: cuts sheer walls into the sides of the massifs, so the
## direct way up a mountain is blocked and the player has to find the side that leads up.
##
## A scarp is an arc on one side of a peak, at the distance where the ground first falls under a
## level partway up it. Every cell just outside the arc drops by the wall's height, and the drop fades
## out further down the slope, so the wall stands over a gentler bench at its foot. Cells inside the
## arc keep their height, so no top moves. The wall's ends taper into the slope, and noise moves the
## arc in and out so the wall runs in a jagged line. A wall that followed a contour instead ran into
## every gully and cut gorges that filled with lakes. An arc cuts across gullies and spurs alike, as
## a scarp along a fault or a hard layer of rock does.
##
## Walls keep off the side of a massif with soft rock (see Massifs), which erosion leaves walkable,
## so most mountains keep a way up that needs no mend.

## Walls on each contender, and the chance of one wall on any other peak. Raising them blocks more
## of each mountain. Walls on the other peaks too keep a wall from giving a contender away.
const CONTENDER_WALLS: int = 2
const OTHER_CHANCE: float = 0.6
## Wall heights against a summit of 1.0, from 150 to 400 m. Lower walls read as crags, and taller
## ones split a contender into a top block on a wall.
const CONTENDER_DROP := Vector2(0.25, 0.4)
const OTHER_DROP := Vector2(0.15, 0.25)
## How high on its peak a wall's top stands, from the peak's base (0) to its top (1). The base is its
## key saddle, but at least BASE of its height, since the summit's saddle is the sea. Higher puts the
## wall closer to the top, where the slopes are shorter.
const LEVEL := Vector2(0.35, 0.65)
const BASE: float = 0.4
## Least a wall stands under its top, so the survey zone around the top stays above it.
const TOP_MARGIN: float = 0.08
## Least height a wall's foot keeps above the sea, so a wall never cuts the land into the sea.
const FOOT_HEIGHT: float = 0.06
## Smallest drop worth a wall. A lower one is a step the cliff check may clear as a speck.
const MIN_DROP: float = 0.1
## How much the bench under a wall eases the slope, from 0 (the fade takes the whole slope below)
## to 1 (the slope below goes flat). Raising it gives a flatter, shorter bench.
const BENCH: float = 0.6
## Half the angle a wall spans around its top, in radians. Wider walls block more of the mountain.
const HALF_SPAN := Vector2(deg_to_rad(40.0), deg_to_rad(75.0))
## Share of the span at each end over which the wall tapers into the slope.
const TAPER: float = 0.35
## Least angle between a wall's middle and the side of soft rock. At PI / 2 the walls stay on the
## far half of the mountain.
const SOFT_CLEARANCE: float = PI / 2.0
## Cells around another peak's top that no wall lowers, out to where the walls reach full height.
## A wall that cut under a neighbor's top could drop a contender out of the band.
const KEEP_TOP := Vector2(10.0, 25.0)
## How far the noise moves the wall in and out, as a share of its distance from the top, and how
## wide its bumps are, in cells. Raising the share makes the wall zigzag more across the slope.
const JAG_SHARE: float = 0.15
const JAG_CELLS: float = 18.0
## Height over the wall's top across which it fades out where it meets higher land, so it doesn't
## cut a wall facing back up into another mountain's side.
const RISE_FADE: float = 0.05
## Fewest cells between the top and a wall, so the survey zone and the top stay whole.
const MIN_RADIUS: float = 12.0
## Most cells from the top that a wall or its bench reaches. A wall further out than that lies on
## the lowland rather than on the mountain.
const REACH: float = 150.0


## Cuts the walls into data.height, in place, and returns a mask with 1 on the cells beside each
## wall's drop. Needs data.peaks and data.contenders. softness holds Massifs' soft rock, or is empty.
static func cut(data: IslandData, rng: RandomNumberGenerator, softness: PackedFloat32Array) -> PackedByteArray:
	var size: int = IslandData.SIZE
	var mask := PackedByteArray()
	mask.resize(size * size)
	var jag := Height.make_noise(rng, 1.0 / JAG_CELLS, 2)
	var tops := PackedInt32Array()
	for peak: Peak in data.peaks:
		tops.append(peak.cell)
	for peak: Peak in data.peaks:
		var contender: bool = data.contenders.has(peak.cell)
		var walls: int = CONTENDER_WALLS if contender else (1 if rng.randf() < OTHER_CHANCE else 0)
		var soft: float = _soft_angle(peak.cell, softness)
		# The walls share the side away from the soft rock, each in its own part of it. NAN != NAN.
		var free: float = TAU - 2.0 * SOFT_CLEARANCE if soft == soft else TAU
		var first: float = (soft + SOFT_CLEARANCE) if soft == soft else rng.randf() * TAU
		for w: int in walls:
			var drops: Vector2 = CONTENDER_DROP if contender else OTHER_DROP
			var middle: float = first + free * (w + rng.randf_range(0.2, 0.8)) / walls
			var half: float = rng.randf_range(HALF_SPAN.x, HALF_SPAN.y)
			var base: float = maxf(peak.height - peak.prominence, peak.height * BASE)
			var level: float = minf(lerpf(base, peak.height, rng.randf_range(LEVEL.x, LEVEL.y)), peak.height - TOP_MARGIN)
			var drop: float = minf(rng.randf_range(drops.x, drops.y), level - FOOT_HEIGHT)
			if drop >= MIN_DROP:
				_wall(data, peak.cell, middle, half, level, drop, jag, tops, mask)
	return mask


## Cuts one wall around top, centered on the angle middle and spanning half to each side, with the
## drop drop. The wall stands where the ground along middle first falls under level, at the same
## distance from the top all along it, and noise moves it in and out. Marks the cells on both sides
## of its drop in mask.
static func _wall(data: IslandData, top: int, middle: float, half: float, level: float, drop: float, jag: FastNoiseLite, tops: PackedInt32Array, mask: PackedByteArray) -> void:
	var size: int = IslandData.SIZE
	var h: PackedFloat32Array = data.height
	var center: Vector2 = IslandData.center(top)
	var along := Vector2.from_angle(middle)
	var radius: float = 0.0
	while radius < REACH and h[_cell_at(center + along * radius)] >= level:
		radius += 1.0
	if radius >= REACH * 0.7 or radius < MIN_RADIUS:
		return
	# The bench runs out where the slope above the wall, carried on, would have taken the drop, so
	# the ground under the wall still falls away from it.
	var slope: float = (h[top] - level) / radius
	var outer: float = radius * (1.0 + JAG_SHARE)
	var bench: float = minf(drop / (BENCH * slope), REACH - outer)
	outer += bench
	var lowered := PackedInt32Array()
	var tx: int = top % size
	var ty: int = top / size
	var span: int = ceili(outer)
	for y: int in range(maxi(ty - span, 1), mini(ty + span + 1, size - 1)):
		for x: int in range(maxi(tx - span, 1), mini(tx + span + 1, size - 1)):
			var cell: int = y * size + x
			if data.main_island[cell] == 0:
				continue
			var offset := Vector2(x - tx, y - ty)
			var distance: float = offset.length()
			var line: float = radius * (1.0 + jag.get_noise_2d(x, y) * JAG_SHARE)
			if distance <= line or distance > outer:
				continue
			var weight: float = _weight(offset.angle(), middle, half) * _keep(cell, top, tops) \
					* smoothstep(level + RISE_FADE, level, h[cell])
			var fade: float = 1.0 - (distance - line) / bench
			if weight > 0.0 and fade > 0.0:
				h[cell] = maxf(h[cell] - drop * weight * fade, minf(h[cell], FOOT_HEIGHT))
				lowered.append(cell)
	# The cells that now step down to a lowered neighbor by more than the walk limit are the wall's
	# top, and the lowered cells under them its foot.
	for cell: int in lowered:
		for next: int in [cell - 1, cell + 1, cell - size, cell + size]:
			if h[next] - h[cell] > Walkability.MAX_SLOPE:
				mask[cell] = 1
				mask[next] = 1


## The cell under point, clamped to the grid.
static func _cell_at(point: Vector2) -> int:
	var size: int = IslandData.SIZE
	return IslandData.index(clampi(int(point.x), 0, size - 1), clampi(int(point.y), 0, size - 1))


## 1 in the middle of a wall's span, falling to 0 over the TAPER share at each end.
static func _weight(angle: float, middle: float, half: float) -> float:
	var off: float = absf(angle_difference(middle, angle))
	return smoothstep(half, half * (1.0 - TAPER), off)


## 0 near the top of any peak but top itself, rising to 1 at KEEP_TOP.y cells from it.
static func _keep(cell: int, top: int, tops: PackedInt32Array) -> float:
	var keep: float = 1.0
	var here: Vector2 = IslandData.center(cell)
	for other: int in tops:
		if other != top:
			keep = minf(keep, smoothstep(KEEP_TOP.x, KEEP_TOP.y, here.distance_to(IslandData.center(other))))
	return keep


## The angle from top toward the soft rock around it, within 120 cells, or NAN when there is none.
static func _soft_angle(top: int, softness: PackedFloat32Array) -> float:
	if softness.is_empty():
		return NAN
	var size: int = IslandData.SIZE
	var sum := Vector2.ZERO
	var tx: int = top % size
	var ty: int = top / size
	for y: int in range(maxi(ty - 120, 0), mini(ty + 121, size), 4):
		for x: int in range(maxi(tx - 120, 0), mini(tx + 121, size), 4):
			var s: float = softness[IslandData.index(x, y)]
			if s > 0.0:
				sum += Vector2(x - tx, y - ty).normalized() * s
	return sum.angle() if sum.length() > 0.0 else NAN
