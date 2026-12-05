class_name SectorParallax
extends Node2D

signal sector_applied(sector_id: int)

const COLOR_DAY: Color = Color("#CBD4CE")
const COLOR_NIGHT: Color = Color("#5C6E9E")
const COLOR_ENDING_THREE: Color = Color("#FFFFFF")

const TEX_FG_UNIVERSAL: Texture2D = preload("res://assets/backgrounds/fg_framing_universal.png")
const TEX_S1_BG: Texture2D = preload("res://assets/backgrounds/sector1_bg.png")
const TEX_S1_MG: Texture2D = preload("res://assets/backgrounds/sector1_mg.png")
const TEX_S2_BG: Texture2D = preload("res://assets/backgrounds/sector2_bg.png")
const TEX_S2_MG: Texture2D = preload("res://assets/backgrounds/sector2_mg.png")
const TEX_S3_BG: Texture2D = preload("res://assets/backgrounds/sector3_bg.png")
const TEX_S3_BG_TILEABLE: Texture2D = preload("res://assets/backgrounds/sector3_bg_tileable.png")
const TEX_S3_MG: Texture2D = preload("res://assets/backgrounds/sector3_mg.png")

@export_range(1, 3) var initial_sector: int = 1
@export var sync_with_game_state: bool = true
@export var use_tileable_sector3_bg: bool = false
@export var modulate_transition_sec: float = 0.8

@onready var bg_parallax: Parallax2D = $BGParallax
@onready var bg_sprite: Sprite2D = $BGParallax/BGSprite
@onready var mg_parallax: Parallax2D = $MGParallax
@onready var mg_sprite: Sprite2D = $MGParallax/MGSprite
@onready var fg_parallax: Parallax2D = $FGParallax
@onready var fg_sprite: Sprite2D = $FGParallax/FGSprite
@onready var world_modulate: CanvasModulate = $WorldModulate

var current_sector_id: int = 1
var current_climate_label: String = "DAY (#CBD4CE)"
var _ending_three_active: bool = false
var _modulate_tween: Tween = null


func _ready() -> void:
	fg_sprite.texture = TEX_FG_UNIVERSAL
	apply_sector(initial_sector, use_tileable_sector3_bg)

	TimeManager.phase_changed.connect(_on_time_phase_changed)
	GuideManager.guide_os_terminated.connect(_on_guide_os_terminated)
	GameState.ending_triggered.connect(_on_ending_triggered)
	if sync_with_game_state:
		GameState.room_changed.connect(_on_room_changed)

	_ending_three_active = (GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE)
	_apply_climate_color(TimeManager.current_phase, true)


func apply_sector(sector_id: int, use_tileable_bg: bool = false) -> void:
	var clamped_id: int = clampi(sector_id, 1, 3)
	current_sector_id = clamped_id

	match clamped_id:
		1:
			bg_sprite.texture = TEX_S1_BG
			mg_sprite.texture = TEX_S1_MG
		2:
			bg_sprite.texture = TEX_S2_BG
			mg_sprite.texture = TEX_S2_MG
		3:
			bg_sprite.texture = TEX_S3_BG_TILEABLE if use_tileable_bg else TEX_S3_BG
			mg_sprite.texture = TEX_S3_MG

	sector_applied.emit(current_sector_id)


func set_preview_climate(mode: int) -> void:
	match mode:
		1:
			_ending_three_active = false
			TimeManager.set_phase(TimeManager.Phase.DAY)
			_apply_climate_color(TimeManager.Phase.DAY, true)
		2:
			_ending_three_active = false
			TimeManager.set_phase(TimeManager.Phase.NIGHT)
			_apply_climate_color(TimeManager.Phase.NIGHT, true)
		3:
			_ending_three_active = true
			_apply_climate_color(TimeManager.current_phase, true)


func _on_room_changed(_room_id: StringName, sector: GameState.SectorId, room_bounds: Rect2) -> void:
	var mapped_sector: int = 1
	var tileable_bg: bool = use_tileable_sector3_bg

	match sector:
		GameState.SectorId.CAPSULE, GameState.SectorId.CAVES_RUINS:
			mapped_sector = 1
		GameState.SectorId.SURFACE:
			mapped_sector = 2
		GameState.SectorId.HIDDEN_TERMINAL:
			mapped_sector = 3
			if room_bounds.size.x > 432.0:
				tileable_bg = true

	apply_sector(mapped_sector, tileable_bg)


func _on_time_phase_changed(phase: TimeManager.Phase) -> void:
	_apply_climate_color(phase, false)


func _on_guide_os_terminated() -> void:
	_ending_three_active = true
	_apply_climate_color(TimeManager.current_phase, false)


func _on_ending_triggered(ending: GameState.EndingType) -> void:
	if ending == GameState.EndingType.PROTOCOL_RUPTURE:
		_ending_three_active = true
		_apply_climate_color(TimeManager.current_phase, false)


func _apply_climate_color(phase: TimeManager.Phase, instant: bool) -> void:
	var target_color: Color = COLOR_ENDING_THREE
	if _ending_three_active:
		current_climate_label = "FIM 3 (#FFFFFF)"
	elif phase == TimeManager.Phase.NIGHT:
		target_color = COLOR_NIGHT
		current_climate_label = "NIGHT (#5C6E9E)"
	else:
		target_color = COLOR_DAY
		current_climate_label = "DAY (#CBD4CE)"

	if _modulate_tween != null and _modulate_tween.is_valid():
		_modulate_tween.kill()

	if instant or modulate_transition_sec <= 0.0:
		world_modulate.color = target_color
		return

	_modulate_tween = create_tween()
	_modulate_tween.tween_property(world_modulate, "color", target_color, modulate_transition_sec)\
		.set_trans(Tween.TRANS_SINE)\
		.set_ease(Tween.EASE_IN_OUT)
