class_name Bands
## Splits a loop over the grid's rows into bands that run on the engine's worker threads, for the
## steps where no cell depends on another cell's result. The web build has 4 such threads.

## Bands a loop splits into. More than there are threads, so a thread that gets a band of open sea
## goes on to another one.
const COUNT: int = 16


## Calls work with the first row of each band and the row after its last, and returns the results in
## the order of the bands. work runs on several threads at once, so it must write only to arrays of
## its own.
static func run(rows: int, work: Callable) -> Array:
	var parts: Array = []
	parts.resize(COUNT)
	var run_band := func(band: int) -> void:
		parts[band] = work.call(rows * band / COUNT, rows * (band + 1) / COUNT)
	# High priority, since Godot keeps most of the threads free of low priority tasks.
	var group: int = WorkerThreadPool.add_group_task(run_band, COUNT, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(group)
	return parts


## run() for a work that returns its rows as a PackedFloat32Array, joined to one array.
static func floats(rows: int, work: Callable) -> PackedFloat32Array:
	var joined := PackedFloat32Array()
	for part: PackedFloat32Array in run(rows, work):
		joined.append_array(part)
	return joined
