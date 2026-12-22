class_name RunSave
extends RefCounted
## The run in progress, kept in one slot so the player can quit and continue later. The seed rebuilds
## the island, so the save holds only what the player has done on it. A survey, an open note or the
## summit's ending can't be saved halfway, so a survey under way counts as not started.

const PATH: String = "user://run.save"
## Raise it when the fields change, so an old save is dropped instead of loaded wrong.
const FORMAT: int = 2

var island_seed: int = 0
## The island's fingerprint() when saved. A generator change can make the same seed build another
## island, and then the save is dropped instead of putting the player in a wall and their finds where
## no varde stands. The counts of peaks and vardes often stayed the same on a changed island.
var island_print: int = 0
## Knowledge.levels, one byte per cell.
var levels := PackedByteArray()
var hour: float = Sun.START_HOUR
var position := Vector2.ZERO
var facing := Vector2.DOWN
## The peaks the player has built a varde on, as indexes into the island's peaks, and where each
## varde stands, since it stands beside the top when the top is too steep.
var built_peaks := PackedInt32Array()
var built_at := PackedVector3Array()
var found_vardes := PackedInt32Array()
var read_notes := PackedInt32Array()
var walked := PackedVector2Array()
## The camera's quarter turns from north and its zoom step.
var quarters: int = 0
var zoom_step: int = 0


## Writes the save to path. The levels are compressed, since they run in long stretches of 0 and 1
## and the web build writes the file to IndexedDB.
func write(path: String = PATH) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_var({
		"format": FORMAT,
		"seed": island_seed,
		"island": island_print,
		"levels": levels.compress(FileAccess.COMPRESSION_ZSTD),
		"hour": hour,
		"position": position,
		"facing": facing,
		"built_peaks": built_peaks,
		"built_at": built_at,
		"found": found_vardes,
		"read": read_notes,
		"walked": walked,
		"quarters": quarters,
		"zoom_step": zoom_step,
	})
	return OK


## The save at path, or null if there is none or it is from another format.
static func read(path: String = PATH) -> RunSave:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var data: Variant = file.get_var()
	if not data is Dictionary or data.get("format") != FORMAT:
		return null
	var save := RunSave.new()
	save.island_seed = data["seed"]
	save.island_print = data["island"]
	save.levels = (data["levels"] as PackedByteArray).decompress(IslandData.SIZE * IslandData.SIZE, FileAccess.COMPRESSION_ZSTD)
	save.hour = data["hour"]
	save.position = data["position"]
	save.facing = data["facing"]
	save.built_peaks = data["built_peaks"]
	save.built_at = data["built_at"]
	save.found_vardes = data["found"]
	save.read_notes = data["read"]
	save.walked = data["walked"]
	save.quarters = data["quarters"]
	save.zoom_step = data["zoom_step"]
	if save.levels.size() != IslandData.SIZE * IslandData.SIZE:
		return null
	return save


## Deletes the save at path, if there is one.
static func erase(path: String = PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## True if the save belongs to island as it generates now.
func fits(island: IslandData) -> bool:
	return island.island_seed == island_seed and fingerprint(island) == island_print


## A hash of what a save depends on: the ground, where the player can stand, and the old vardes. It
## reads the whole grid, so keep the result instead of calling it for every save.
static func fingerprint(island: IslandData) -> int:
	return hash([island.height, island.cliff, island.lake, island.vardes])
