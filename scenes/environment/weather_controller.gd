class_name WeatherController
extends Node2D

@onready var rain_particles: CPUParticles2D = $RainParticles
@onready var dust_particles: CPUParticles2D = $DustParticles

var _is_sheltered_room: bool = true


func _ready() -> void:
	TimeManager.rain_state_changed.connect(_on_rain_state_changed)
	GameState.room_changed.connect(_on_room_changed)
	_sync_particles()


func _process(_delta: float) -> void:
	var active_cam: Camera2D = get_viewport().get_camera_2d()
	if active_cam != null:
		global_position = active_cam.global_position


func set_sheltered(sheltered: bool) -> void:
	_is_sheltered_room = sheltered
	_sync_particles()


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
