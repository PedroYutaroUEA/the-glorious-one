class_name WeatherController
extends Node2D

const AMB_RAIN_LOOP: AudioStream = preload("res://assets/audio/sfx/amb_rain_loop.wav")
const RAIN_VOLUME_ACTIVE_DB: float = -11.0
const RAIN_VOLUME_MUTED_DB: float = -80.0
const RAIN_FADE_SPEED_DB: float = 48.0

@onready var rain_particles: CPUParticles2D = $RainParticles
@onready var dust_particles: CPUParticles2D = $DustParticles

var _is_sheltered_room: bool = true
var _rain_ambience_player: AudioStreamPlayer = null
var _rain_audio_target_active: bool = false


func _ready() -> void:
	_setup_rain_audio()
	TimeManager.rain_state_changed.connect(_on_rain_state_changed)
	GameState.room_changed.connect(_on_room_changed)
	_sync_particles()


func _process(delta: float) -> void:
	var active_cam: Camera2D = get_viewport().get_camera_2d()
	if active_cam != null:
		global_position = active_cam.global_position
	_update_rain_audio_fade(delta)


func set_sheltered(sheltered: bool) -> void:
	_is_sheltered_room = sheltered
	_sync_particles()


func is_rain_audio_active() -> bool:
	return _rain_audio_target_active and _rain_ambience_player != null and _rain_ambience_player.playing


func get_rain_audio_player() -> AudioStreamPlayer:
	return _rain_ambience_player


func _setup_rain_audio() -> void:
	_rain_ambience_player = AudioStreamPlayer.new()
	_rain_ambience_player.name = "RainAmbiencePlayer"
	_rain_ambience_player.bus = &"SFX"
	_rain_ambience_player.volume_db = RAIN_VOLUME_MUTED_DB
	var wav: AudioStreamWAV = AMB_RAIN_LOOP as AudioStreamWAV
	if wav != null and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		var loop_copy: AudioStreamWAV = wav.duplicate() as AudioStreamWAV
		if loop_copy != null:
			loop_copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
			_rain_ambience_player.stream = loop_copy
		else:
			_rain_ambience_player.stream = AMB_RAIN_LOOP
	else:
		_rain_ambience_player.stream = AMB_RAIN_LOOP
	add_child(_rain_ambience_player)


func _on_rain_state_changed(_is_raining: bool) -> void:
	_sync_particles()


func _on_room_changed(_room_id: StringName, sector: GameState.SectorId, _room_bounds: Rect2) -> void:
	_is_sheltered_room = (sector != GameState.SectorId.SURFACE)
	_sync_particles()


func _sync_particles() -> void:
	var rain_active: bool = TimeManager.is_raining and not _is_sheltered_room
	rain_particles.emitting = rain_active
	rain_particles.visible = rain_active

	dust_particles.emitting = _is_sheltered_room
	dust_particles.visible = _is_sheltered_room

	_rain_audio_target_active = rain_active
	if _rain_ambience_player != null:
		if rain_active:
			if not _rain_ambience_player.playing:
				_rain_ambience_player.volume_db = RAIN_VOLUME_ACTIVE_DB if DisplayServer.get_name() == "headless" else -36.0
				_rain_ambience_player.play()
		else:
			if DisplayServer.get_name() == "headless":
				_rain_ambience_player.volume_db = RAIN_VOLUME_MUTED_DB
				_rain_ambience_player.stop()


func _update_rain_audio_fade(delta: float) -> void:
	if _rain_ambience_player == null:
		return
	if _rain_audio_target_active:
		if not _rain_ambience_player.playing:
			_rain_ambience_player.volume_db = -36.0
			_rain_ambience_player.play()
		_rain_ambience_player.volume_db = move_toward(
			_rain_ambience_player.volume_db,
			RAIN_VOLUME_ACTIVE_DB,
			RAIN_FADE_SPEED_DB * delta
		)
	elif _rain_ambience_player.playing:
		_rain_ambience_player.volume_db = move_toward(
			_rain_ambience_player.volume_db,
			RAIN_VOLUME_MUTED_DB,
			RAIN_FADE_SPEED_DB * delta
		)
		if _rain_ambience_player.volume_db <= -55.0:
			_rain_ambience_player.stop()
