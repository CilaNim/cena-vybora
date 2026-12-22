extends Node

## Preloaded SFX manager with 7 WAV streams for 'The Cost' v1.1.0.

const POOL_SIZE: int = 5

const SFX_STREAMS: Dictionary = {
	"sfx_click": preload("res://assets/audio/sfx_click.wav"),
	"sfx_step": preload("res://assets/audio/sfx_step.wav"),
	"sfx_stat_info": preload("res://assets/audio/sfx_stat_info.wav"),
	"sfx_week_tick": preload("res://assets/audio/sfx_week_tick.wav"),
	"sfx_stage_up": preload("res://assets/audio/sfx_stage_up.wav"),
	"sfx_ending_good": preload("res://assets/audio/sfx_ending_good.wav"),
	"sfx_ending_bad": preload("res://assets/audio/sfx_ending_bad.wav"),
}

var is_muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _cursor: int = 0


func _ready() -> void:
	for _idx in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)


func play_sfx(sfx_name: String, volume_db: float = -4.0) -> void:
	if is_muted or _players.is_empty():
		return
	if not SFX_STREAMS.has(sfx_name):
		push_warning("Unknown SFX requested: %s" % sfx_name)
		return
	var player: AudioStreamPlayer = _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	player.stream = SFX_STREAMS[sfx_name]
	player.volume_db = volume_db
	player.play()


func toggle_mute() -> bool:
	is_muted = not is_muted
	return is_muted
