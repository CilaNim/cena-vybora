extends Node

## Preloaded SFX and dynamic Music bus manager for 'The Cost' v1.5.0.

const POOL_SIZE: int = 5
const MUSIC_BUS_NAME: String = "Music"
const MUSIC_DEFAULT_VOLUME_DB: float = -18.0
const MUSIC_DEFAULT_CUTOFF_HZ: float = 19000.0
const MUSIC_DEFAULT_REVERB_WET: float = 0.10
const MUSIC_DEFAULT_REVERB_ROOM: float = 0.45
const MUSIC_STREAM: AudioStream = preload("res://assets/audio/music_ambient.wav")

const SFX_STREAMS: Dictionary = {
	"sfx_click": preload("res://assets/audio/sfx_click.wav"),
	"sfx_step": preload("res://assets/audio/sfx_step.wav"),
	"sfx_stat_info": preload("res://assets/audio/sfx_stat_info.wav"),
	"sfx_week_tick": preload("res://assets/audio/sfx_week_tick.wav"),
	"sfx_stage_up": preload("res://assets/audio/sfx_stage_up.wav"),
	"sfx_ending_good": preload("res://assets/audio/sfx_ending_good.wav"),
	"sfx_ending_bad": preload("res://assets/audio/sfx_ending_bad.wav"),
	"sfx_crisis_hit": preload("res://assets/audio/sfx/sfx_crisis_hit.wav"),
}

var is_muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _music_player: AudioStreamPlayer = null
var _music_bus_idx: int = -1
var _lpf_effect: AudioEffectLowPassFilter = null
var _reverb_effect: AudioEffectReverb = null
var _cur_cutoff_hz: float = MUSIC_DEFAULT_CUTOFF_HZ
var _cur_reverb_wet: float = MUSIC_DEFAULT_REVERB_WET


func _ready() -> void:
	for _idx in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_players.append(player)

	_ensure_music_bus()
	_setup_music_player()


func _ensure_music_bus() -> void:
	_music_bus_idx = AudioServer.get_bus_index(MUSIC_BUS_NAME)
	if _music_bus_idx == -1:
		AudioServer.add_bus()
		_music_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_music_bus_idx, MUSIC_BUS_NAME)
		AudioServer.set_bus_send(_music_bus_idx, "Master")

	var eff_count: int = AudioServer.get_bus_effect_count(_music_bus_idx)
	if eff_count < 1 or not (AudioServer.get_bus_effect(_music_bus_idx, 0) is AudioEffectLowPassFilter):
		if eff_count >= 1:
			AudioServer.remove_bus_effect(_music_bus_idx, 0)
		var lpf := AudioEffectLowPassFilter.new()
		lpf.cutoff_hz = MUSIC_DEFAULT_CUTOFF_HZ
		AudioServer.add_bus_effect(_music_bus_idx, lpf, 0)
	_lpf_effect = AudioServer.get_bus_effect(_music_bus_idx, 0) as AudioEffectLowPassFilter

	eff_count = AudioServer.get_bus_effect_count(_music_bus_idx)
	if eff_count < 2 or not (AudioServer.get_bus_effect(_music_bus_idx, 1) is AudioEffectReverb):
		if eff_count >= 2:
			AudioServer.remove_bus_effect(_music_bus_idx, 1)
		var reverb := AudioEffectReverb.new()
		reverb.wet = MUSIC_DEFAULT_REVERB_WET
		reverb.room_size = MUSIC_DEFAULT_REVERB_ROOM
		AudioServer.add_bus_effect(_music_bus_idx, reverb, 1)
	_reverb_effect = AudioServer.get_bus_effect(_music_bus_idx, 1) as AudioEffectReverb

	_apply_bus_effects()
	AudioServer.set_bus_mute(_music_bus_idx, is_muted)


func _setup_music_player() -> void:
	var stream_to_play: AudioStream = MUSIC_STREAM
	if stream_to_play is AudioStreamWAV:
		var wav: AudioStreamWAV = (stream_to_play as AudioStreamWAV).duplicate() as AudioStreamWAV
		if wav != null:
			var bytes_per_sample: int = 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
			var channels: int = 2 if wav.stereo else 1
			var frame_count: int = 0
			if wav.format == AudioStreamWAV.FORMAT_8_BITS or wav.format == AudioStreamWAV.FORMAT_16_BITS:
				frame_count = int(floor(float(wav.data.size()) / float(maxi(1, bytes_per_sample * channels))))
			else:
				frame_count = int(round(wav.get_length() * float(wav.mix_rate)))
			if frame_count > 0:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = frame_count
			stream_to_play = wav

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = MUSIC_BUS_NAME
	_music_player.stream = stream_to_play
	_music_player.volume_db = MUSIC_DEFAULT_VOLUME_DB
	add_child(_music_player)
	if not is_muted:
		_music_player.play()


func _apply_bus_effects() -> void:
	if _lpf_effect != null:
		_lpf_effect.cutoff_hz = _cur_cutoff_hz
	if _reverb_effect != null:
		_reverb_effect.wet = _cur_reverb_wet


func update_music_atmosphere(age: int, mind: int, delta: float = -1.0) -> void:
	var target_cutoff: float = MUSIC_DEFAULT_CUTOFF_HZ
	var target_wet: float = MUSIC_DEFAULT_REVERB_WET
	if mind < 35:
		target_cutoff = clampf(1400.0 + (float(mind) / 35.0) * 1200.0, 1400.0, 2600.0)
		target_wet = 0.40
	elif age >= 60:
		target_cutoff = 6500.0
		target_wet = 0.22

	if delta < 0.0:
		_cur_cutoff_hz = target_cutoff
		_cur_reverb_wet = target_wet
	else:
		var weight: float = clampf(delta * 2.5, 0.0, 1.0)
		_cur_cutoff_hz = lerpf(_cur_cutoff_hz, target_cutoff, weight)
		_cur_reverb_wet = lerpf(_cur_reverb_wet, target_wet, weight)
	_apply_bus_effects()


func get_music_cutoff_hz() -> float:
	return _cur_cutoff_hz


func get_music_reverb_wet() -> float:
	return _cur_reverb_wet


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
	if _music_bus_idx >= 0:
		AudioServer.set_bus_mute(_music_bus_idx, is_muted)
	if _music_player != null:
		if is_muted:
			_music_player.stop()
		elif not _music_player.playing:
			_music_player.play()
	return is_muted
