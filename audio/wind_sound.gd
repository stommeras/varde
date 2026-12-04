class_name WindSound
extends Node
## The sound of the wind, the main sound on the mountains. A low rumble is always there, and a
## whistle comes in with gusts and height. Both follow Wind.gust() on the clock Ambient keeps, so a
## gust sounds as the leaves and snow blow.

## The seed of the wind's noise. The wind doesn't depend on the island (see Wind), so it is fixed.
const NOISE_SEED: int = 152
## Volume, from 0 to 1, of each layer at sea level and on the summit in a full gust. Raising the
## summit values makes the mountains windier, raising the sea-level ones fills the shore with wind.
## The summit values sum to under 1 / Synth.PEAK, so the two layers can't clip together.
const SEA_LEVEL: Dictionary[Synth.WindLayer, float] = { Synth.WindLayer.LOW: 0.2, Synth.WindLayer.HIGH: 0.05 }
const SUMMIT: Dictionary[Synth.WindLayer, float] = { Synth.WindLayer.LOW: 0.5, Synth.WindLayer.HIGH: 0.6 }
## The share of a layer's volume left in calm air. Lowering one makes the gusts stand out more.
const CALM: Dictionary[Synth.WindLayer, float] = { Synth.WindLayer.LOW: 0.6, Synth.WindLayer.HIGH: 0.15 }
## The whistle's playback speed in calm air and in a full gust. A faster whistle sounds higher and
## harder, so raising GUST_PITCH makes gusts shriek more.
const CALM_PITCH: float = 0.9
const GUST_PITCH: float = 1.15

## The player whose height raises the wind.
var player: Player
var _island: IslandData
## The terrain's highest point in world units, where the height share reaches 1.
var _summit: float = 1.0
var _players: Dictionary[Synth.WindLayer, AudioStreamPlayer] = {}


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


## The volume, from 0 to 1, of layer at gust strength gust and height share height, which is 0 at
## sea level and 1 on the summit.
static func level(layer: Synth.WindLayer, gust: float, height: float) -> float:
	return lerpf(SEA_LEVEL[layer], SUMMIT[layer], height) * lerpf(CALM[layer], 1.0, gust)


## Starts the wind over island.
func start(island: IslandData) -> void:
	_island = island
	if not island.peaks.is_empty():
		_summit = maxf(island.height[island.peaks[0].cell] * IslandTerrain.SUMMIT_HEIGHT, 0.001)
	_apply()
	for sound: AudioStreamPlayer in _players.values():
		sound.play()


func _process(_delta: float) -> void:
	if _island != null:
		_apply()


func _apply() -> void:
	var gust: float = Wind.gust(Wind.now)
	var height: float = clampf(Player.height_at(_island, player.grid_position) / _summit, 0.0, 1.0)
	for layer: Synth.WindLayer in _players:
		_players[layer].volume_linear = level(layer, gust, height)
	_players[Synth.WindLayer.HIGH].pitch_scale = lerpf(CALM_PITCH, GUST_PITCH, gust)
