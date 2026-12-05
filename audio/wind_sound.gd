class_name WindSound
extends Node
## The sound of the wind. Calm air is quiet but for a soft breath now and then, and gusts bring in a
## rumble and a whistle that grow with height. The gusts follow Wind.gust_at() over the player, on
## the clock Ambient keeps, eased by swell(), so a gust is heard as the leaves around the player blow.

## The seed of the wind's noise. The wind doesn't depend on the island (see Wind), so it is fixed.
const NOISE_SEED: int = 152
## Volume, from 0 to 1, of each layer at sea level and on the summit in a full gust. Raising the
## summit values makes the mountains windier, raising the sea-level ones makes gusts on the shore
## louder. At 0.5 and 0.6 on the summit the wind roared like a wind tunnel, and at 0.15 and 0.18 a
## gust at full volume still sounded too intense. A full gust now plays at about -42 dB on the shore
## and -33 dB on the summit, a few dB over a breath.
const SEA_LEVEL: Dictionary[Synth.WindLayer, float] = { Synth.WindLayer.LOW: 0.03, Synth.WindLayer.HIGH: 0.015 }
const SUMMIT: Dictionary[Synth.WindLayer, float] = { Synth.WindLayer.LOW: 0.075, Synth.WindLayer.HIGH: 0.09 }
## Seconds each of swell()'s two stages takes to close about two thirds of the gap to a rising and
## a falling gust. A gust goes from calm to full in about a second, which the leaves show well
## but which made the sound start and stop abruptly. At 1.5 and 2.5 a gust swells in over about 5 s
## and dies away over about 8 s. Raising them makes the wind smoother and short gusts quieter.
const SWELL_RISE: float = 1.5
const SWELL_FALL: float = 2.5
## The whistle's playback speed in calm air and in a full gust. A faster whistle sounds higher and
## harder, so raising GUST_PITCH makes gusts shriek more. At 1.15 gusts sounded shrill.
const CALM_PITCH: float = 0.9
const GUST_PITCH: float = 1.05
## Different breaths to pick from. More variants repeat less often and take longer to render.
const BREATH_VARIANTS: int = 4
## The range in seconds between two breaths. Lowering it fills the calm with more breaths.
const BREATH_GAP_MIN: float = 15.0
const BREATH_GAP_MAX: float = 40.0
## A breath plays only while the gust is under this. Above it the gust's own sound takes over.
const BREATH_GUST: float = 0.1
## Volume of a breath at sea level and on the summit. Raising them makes the calm less calm. Halved
## with the gusts, so a gust still plays a few dB over a breath.
const BREATH_SEA_LEVEL: float = 0.03
const BREATH_SUMMIT: float = 0.06

## The player whose height raises the wind.
var player: Player
var _island: IslandData
## The terrain's highest point in world units, where the height share reaches 1.
var _summit: float = 1.0
var _players: Dictionary[Synth.WindLayer, AudioStreamPlayer] = {}
var _breath := AudioStreamPlayer.new()
var _breaths: Array[AudioStreamWAV] = []
## The heard gust as swell() eases it, with its last stage in y.
var _swell := Vector2.ZERO
## Seconds of play until the next breath.
var _breath_in: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Plays on while the pause menu is open, so its volume slider can be heard.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for layer: Synth.WindLayer in Synth.WindLayer.values():
		var sound := AudioStreamPlayer.new()
		sound.stream = Synth.wav(Synth.wind(NOISE_SEED, layer))
		# The web build's default "Sample" playback loops by starting the buffer again once the
		# browser says it has ended, which leaves a gap every loop. "Stream" mixes the loop in Godot.
		sound.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		_players[layer] = sound
		add_child(sound)
	for variant: int in BREATH_VARIANTS:
		_breaths.append(Synth.wav(Synth.breath(NOISE_SEED, variant), false))
	add_child(_breath)
	_rng.seed = NOISE_SEED
	_breath_in = _rng.randf_range(BREATH_GAP_MIN, BREATH_GAP_MAX)


## The volume, from 0 to 1, of layer at gust strength gust and height share height, which is 0 at
## sea level and 1 on the summit. Calm air gives 0.
static func level(layer: Synth.WindLayer, gust: float, height: float) -> float:
	return lerpf(SEA_LEVEL[layer], SUMMIT[layer], height) * gust


## swell eased toward the gust strength gust over delta seconds, through two stages in a row so a
## gust starts and ends gently. The heard gust is the result's y.
static func swell(stages: Vector2, gust: float, delta: float) -> Vector2:
	return Vector2(_ease(stages.x, gust, delta), _ease(stages.y, stages.x, delta))


static func _ease(value: float, target: float, delta: float) -> float:
	var seconds: float = SWELL_RISE if target > value else SWELL_FALL
	return lerpf(value, target, 1.0 - exp(-delta / seconds))


## Starts the wind over island.
func start(island: IslandData) -> void:
	_island = island
	_swell = Vector2.ONE * Wind.gust_at(player.grid_position)
	if not island.peaks.is_empty():
		_summit = maxf(island.height[island.peaks[0].cell] * IslandTerrain.SUMMIT_HEIGHT, 0.001)
	_apply(0.0)
	for sound: AudioStreamPlayer in _players.values():
		sound.play()


func _process(delta: float) -> void:
	if _island != null:
		_apply(0.0 if get_tree().paused else delta)


func _apply(delta: float) -> void:
	_swell = swell(_swell, Wind.gust_at(player.grid_position), delta)
	var gust: float = _swell.y
	var height: float = clampf(Player.height_at(_island, player.grid_position) / _summit, 0.0, 1.0)
	for layer: Synth.WindLayer in _players:
		_players[layer].volume_linear = level(layer, gust, height)
	_players[Synth.WindLayer.HIGH].pitch_scale = lerpf(CALM_PITCH, GUST_PITCH, gust)
	_breath_in -= delta
	if _breath_in <= 0.0:
		_breath_in = _rng.randf_range(BREATH_GAP_MIN, BREATH_GAP_MAX)
		if gust < BREATH_GUST:
			_breath.stream = _breaths[_rng.randi() % _breaths.size()]
			_breath.volume_linear = lerpf(BREATH_SEA_LEVEL, BREATH_SUMMIT, height)
			_breath.play()
