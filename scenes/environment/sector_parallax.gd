class_name SectorParallax
extends Node2D

signal sector_applied(sector_id: int)

const TILE_WIDTH: float = 432.0
const TILE_HEIGHT: float = 240.0

const COLOR_DAY: Color = Color("#CBD4CE")
const COLOR_NIGHT: Color = Color("#5C6E9E")
const COLOR_ENDING_THREE: Color = Color("#FFFFFF")

const CLEAR_COLOR_S1: Color = Color("#141A21")
const CLEAR_COLOR_S2: Color = Color("#6A777A")
const CLEAR_COLOR_S2_INTERIOR: Color = Color("#192022")
const CLEAR_COLOR_S3: Color = Color("#161B1F")

const TEX_FG_UNIVERSAL: Texture2D = preload("res://assets/backgrounds/fg_framing_universal.png")
const TEX_FG_VERTICAL_SHAFT: Texture2D = preload("res://assets/backgrounds/fg_vertical_shaft.png")
const TEX_FG_HORIZONTAL_CORRIDOR: Texture2D = preload("res://assets/backgrounds/fg_horizontal_corridor.png")
const TEX_S1_BG: Texture2D = preload("res://assets/backgrounds/sector1_bg.png")
const TEX_S1_BG_V2: Texture2D = preload("res://assets/backgrounds/sector1_bg_v2.png")
const TEX_S1_MG: Texture2D = preload("res://assets/backgrounds/sector1_mg.png")
const TEX_S1_MG_V2: Texture2D = preload("res://assets/backgrounds/sector1_mg_v2.png")
const TEX_S1_TALL_BG: Texture2D = preload("res://assets/backgrounds/sector1_tall_bg.png")
const TEX_S1_TALL_MG: Texture2D = preload("res://assets/backgrounds/sector1_tall_mg.png")
const TEX_S2_BG: Texture2D = preload("res://assets/backgrounds/sector2_bg.png")
const TEX_S2_BG_V2: Texture2D = preload("res://assets/backgrounds/sector2_bg_v2.png")
const TEX_S2_BG_V3: Texture2D = preload("res://assets/backgrounds/sector2_bg_v3.png")
const TEX_S2_MG: Texture2D = preload("res://assets/backgrounds/sector2_mg.png")
const TEX_S2_MG_V2: Texture2D = preload("res://assets/backgrounds/sector2_mg_v2.png")
const TEX_S2_MG_V3: Texture2D = preload("res://assets/backgrounds/sector2_mg_v3.png")
const TEX_S2_INTERIOR_BG: Texture2D = preload("res://assets/backgrounds/sector2_interior_bg.png")
const TEX_S2_INTERIOR_MG: Texture2D = preload("res://assets/backgrounds/sector2_interior_mg.png")
const TEX_S3_BG: Texture2D = preload("res://assets/backgrounds/sector3_bg.png")
const TEX_S3_BG_TILEABLE: Texture2D = preload("res://assets/backgrounds/sector3_bg_tileable.png")
const TEX_S3_BG_V2: Texture2D = preload("res://assets/backgrounds/sector3_bg_v2.png")
const TEX_S3_MG: Texture2D = preload("res://assets/backgrounds/sector3_mg.png")
const TEX_S3_MG_V2: Texture2D = preload("res://assets/backgrounds/sector3_mg_v2.png")

@export_range(1, 3) var initial_sector: int = 1
@export var sync_with_game_state: bool = true
@export var use_tileable_sector3_bg: bool = false
@export var modulate_transition_sec: float = 0.8

@export_group("Deterministic Variant Pools (Index 0 = Base)")
@export var sector1_bg_variants: Array[Texture2D] = [TEX_S1_BG, TEX_S1_BG_V2]
@export var sector1_mg_variants: Array[Texture2D] = [TEX_S1_MG, TEX_S1_MG_V2]
@export var sector2_bg_variants: Array[Texture2D] = [TEX_S2_BG, TEX_S2_BG_V2, TEX_S2_BG_V3]
@export var sector2_mg_variants: Array[Texture2D] = [TEX_S2_MG, TEX_S2_MG_V2, TEX_S2_MG_V3]
@export var sector3_bg_variants: Array[Texture2D] = [TEX_S3_BG, TEX_S3_BG_V2]
@export var sector3_bg_tileable_variants: Array[Texture2D] = [TEX_S3_BG_TILEABLE, TEX_S3_BG_V2]
@export var sector3_mg_variants: Array[Texture2D] = [TEX_S3_MG, TEX_S3_MG_V2]
@export var fg_box_variants: Array[Texture2D] = [TEX_FG_UNIVERSAL]
@export var fg_vertical_shaft_variants: Array[Texture2D] = [TEX_FG_VERTICAL_SHAFT]
@export var fg_horizontal_corridor_variants: Array[Texture2D] = [TEX_FG_HORIZONTAL_CORRIDOR]

@onready var bg_parallax: Parallax2D = $BGParallax
@onready var bg_sprite: Sprite2D = $BGParallax/BGSprite
@onready var mg_parallax: Parallax2D = $MGParallax
@onready var mg_sprite: Sprite2D = $MGParallax/MGSprite
@onready var fg_parallax: Parallax2D = $FGParallax
@onready var fg_sprite: Sprite2D = $FGParallax/FGSprite
@onready var world_modulate: CanvasModulate = $WorldModulate

var current_sector_id: int = 1
var current_room_seed: int = 0
var current_fg_profile: BaseRoom.FGProfile = BaseRoom.FGProfile.NONE
var current_climate_label: String = "DAY (#CBD4CE)"
var _pending_fg_profile: BaseRoom.FGProfile = BaseRoom.FGProfile.FG_BOX
var _pending_room_sheltered: bool = false
var _pending_variant_override: int = -1
var _pending_use_tint_override: bool = false
var _pending_tint_color: Color = Color.WHITE
var _ending_three_active: bool = false
var _modulate_tween: Tween = null


func _ready() -> void:
	# Run after RoomCamera._process() (priority 0) and also right before rendering so
	# Parallax2D receives the true zoomed camera top-left instead of Godot's unzoomed
	# cam_pos - viewport_size/2 offset (which shifts layers by -240 px at zoom=3).
	process_priority = 100
	bg_parallax.ignore_camera_scroll = true
	mg_parallax.ignore_camera_scroll = true
	fg_parallax.ignore_camera_scroll = true

	apply_sector(initial_sector, use_tileable_sector3_bg, 0)
	_calibrate_parallax_for_room(Rect2(0.0, 0.0, TILE_WIDTH, TILE_HEIGHT), _pending_fg_profile, 0)

	TimeManager.phase_changed.connect(_on_time_phase_changed)
	GameState.ending_triggered.connect(_on_ending_triggered)
	GameState.nexus_restoration_completed.connect(_on_nexus_restoration_completed)
	if sync_with_game_state:
		GameState.room_changed.connect(_on_room_changed)
	if not RenderingServer.frame_pre_draw.is_connected(sync_to_camera):
		RenderingServer.frame_pre_draw.connect(sync_to_camera)

	_ending_three_active = (
		GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE
		or GameState.nexus_restoration_percent >= 100
	)
	_apply_climate_color(TimeManager.current_phase, true)
	sync_to_camera()


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(sync_to_camera):
		RenderingServer.frame_pre_draw.disconnect(sync_to_camera)


func _process(_delta: float) -> void:
	sync_to_camera()


func sync_to_camera() -> void:
	if not is_inside_tree():
		return
	var vp: Viewport = get_viewport()
	if vp == null:
		return

	var xform: Transform2D = vp.get_canvas_transform()
	var sx: float = maxf(xform.x.length(), 0.001)
	var sy: float = maxf(xform.y.length(), 0.001)
	var cam_top_left: Vector2 = Vector2(-xform.origin.x / sx, -xform.origin.y / sy)
	var view_size: Vector2 = vp.get_visible_rect().size / Vector2(sx, sy)

	bg_parallax.screen_offset = cam_top_left
	mg_parallax.screen_offset = cam_top_left
	if current_fg_profile == BaseRoom.FGProfile.FG_VERTICAL_SHAFT:
		fg_parallax.scroll_offset = Vector2((view_size.x - TILE_WIDTH) * 0.5, 0.0)
	fg_parallax.screen_offset = cam_top_left


func set_pending_foreground_profile(has_fg: bool, profile: BaseRoom.FGProfile) -> void:
	_pending_fg_profile = profile if has_fg else BaseRoom.FGProfile.NONE


func set_pending_room_visual_context(
	is_sheltered: bool,
	variant_override: int = -1,
	use_tint_override: bool = false,
	tint_color: Color = Color.WHITE
) -> void:
	_pending_room_sheltered = is_sheltered
	_pending_variant_override = variant_override
	_pending_use_tint_override = use_tint_override
	_pending_tint_color = tint_color


func apply_sector(
	sector_id: int,
	use_tileable_bg: bool = false,
	room_seed: int = 0,
	is_tall_room: bool = false,
	is_sheltered_room: bool = false,
	variant_override: int = -1
) -> void:
	var clamped_id: int = clampi(sector_id, 1, 3)
	current_sector_id = clamped_id
	current_room_seed = room_seed

	match clamped_id:
		1:
			if is_tall_room:
				bg_sprite.texture = TEX_S1_TALL_BG
				mg_sprite.texture = TEX_S1_TALL_MG
			else:
				bg_sprite.texture = _pick_variant_indexed(sector1_bg_variants, TEX_S1_BG, room_seed, 11, variant_override)
				mg_sprite.texture = _pick_variant_indexed(sector1_mg_variants, TEX_S1_MG, room_seed, 17, variant_override)
			RenderingServer.set_default_clear_color(CLEAR_COLOR_S1)
		2:
			if is_sheltered_room or is_tall_room:
				# Sheltered/tall ruins rooms use vertically & horizontally seamless interior masonry (zero sky seam).
				bg_sprite.texture = TEX_S2_INTERIOR_BG
				mg_sprite.texture = TEX_S2_INTERIOR_MG
				RenderingServer.set_default_clear_color(CLEAR_COLOR_S2_INTERIOR)
			else:
				bg_sprite.texture = _pick_variant_indexed(sector2_bg_variants, TEX_S2_BG, room_seed, 23, variant_override)
				mg_sprite.texture = _pick_variant_indexed(sector2_mg_variants, TEX_S2_MG, room_seed, 29, variant_override)
				RenderingServer.set_default_clear_color(CLEAR_COLOR_S2)
		3:
			if use_tileable_bg:
				bg_sprite.texture = _pick_variant_indexed(sector3_bg_tileable_variants, TEX_S3_BG_TILEABLE, room_seed, 31, variant_override)
			else:
				bg_sprite.texture = _pick_variant_indexed(sector3_bg_variants, TEX_S3_BG, room_seed, 37, variant_override)
			mg_sprite.texture = _pick_variant_indexed(sector3_mg_variants, TEX_S3_MG, room_seed, 41, variant_override)
			RenderingServer.set_default_clear_color(CLEAR_COLOR_S3)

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


func _on_room_changed(room_id: StringName, sector: GameState.SectorId, room_bounds: Rect2) -> void:
	var mapped_sector: int = 1
	var tileable_bg: bool = use_tileable_sector3_bg
	var room_seed: int = GameState.get_room_seed(room_id)

	match sector:
		GameState.SectorId.CAPSULE, GameState.SectorId.CAVES_RUINS:
			mapped_sector = 1
		GameState.SectorId.SURFACE:
			mapped_sector = 2
		GameState.SectorId.HIDDEN_TERMINAL:
			mapped_sector = 3
			if room_bounds.size.x > TILE_WIDTH or room_bounds.size.y > TILE_HEIGHT:
				tileable_bg = true

	var is_tall: bool = room_bounds.size.y > TILE_HEIGHT + 0.5
	apply_sector(mapped_sector, tileable_bg, room_seed, is_tall, _pending_room_sheltered, _pending_variant_override)
	_calibrate_parallax_for_room(room_bounds, _pending_fg_profile, room_seed)
	_apply_climate_color(TimeManager.current_phase, true)
	sync_to_camera()


func _calibrate_parallax_for_room(
	room_bounds: Rect2,
	fg_profile: BaseRoom.FGProfile,
	room_seed: int
) -> void:
	var single_height: bool = room_bounds.size.y <= TILE_HEIGHT + 0.5
	var horiz_repeats: int = maxi(4, int(ceilf(maxf(room_bounds.size.x, TILE_WIDTH) / TILE_WIDTH)) + 2)
	var vert_repeats: int = maxi(4, int(ceilf(maxf(room_bounds.size.y, TILE_HEIGHT) / TILE_HEIGHT)) + 2)

	bg_parallax.ignore_camera_scroll = true
	bg_parallax.scroll_offset = Vector2.ZERO
	bg_parallax.scroll_scale = Vector2(0.15, 0.0 if single_height else 0.15)
	bg_parallax.repeat_size = Vector2(TILE_WIDTH, 0.0 if single_height else TILE_HEIGHT)
	bg_parallax.repeat_times = maxi(horiz_repeats, vert_repeats) if not single_height else horiz_repeats

	mg_parallax.ignore_camera_scroll = true
	mg_parallax.scroll_offset = Vector2.ZERO
	mg_parallax.scroll_scale = Vector2(0.45, 0.0 if single_height else 0.45)
	mg_parallax.repeat_size = Vector2(TILE_WIDTH, 0.0 if single_height else TILE_HEIGHT)
	mg_parallax.repeat_times = maxi(horiz_repeats, vert_repeats) if not single_height else horiz_repeats

	current_fg_profile = fg_profile
	fg_parallax.ignore_camera_scroll = true
	match fg_profile:
		BaseRoom.FGProfile.NONE:
			fg_parallax.visible = false
			fg_parallax.scroll_offset = Vector2.ZERO
		BaseRoom.FGProfile.FG_BOX:
			fg_parallax.visible = true
			fg_sprite.texture = _pick_variant(fg_box_variants, TEX_FG_UNIVERSAL, room_seed, 53)
			fg_parallax.scroll_scale = Vector2(1.0, 1.0)
			fg_parallax.repeat_size = Vector2.ZERO
			fg_parallax.repeat_times = 1
			# Anchor via scroll_offset (not position) so Parallax2D never overwrites room origin.
			fg_parallax.scroll_offset = room_bounds.get_center() - Vector2(TILE_WIDTH * 0.5, TILE_HEIGHT * 0.5)
		BaseRoom.FGProfile.FG_VERTICAL_SHAFT:
			fg_parallax.visible = true
			fg_sprite.texture = _pick_variant(fg_vertical_shaft_variants, TEX_FG_VERTICAL_SHAFT, room_seed, 59)
			fg_parallax.scroll_scale = Vector2(0.0, 1.08)
			fg_parallax.repeat_size = Vector2(0.0, TILE_HEIGHT)
			fg_parallax.repeat_times = vert_repeats
			fg_parallax.scroll_offset = Vector2.ZERO
		BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR:
			fg_parallax.visible = true
			fg_sprite.texture = _pick_variant(fg_horizontal_corridor_variants, TEX_FG_HORIZONTAL_CORRIDOR, room_seed, 61)
			fg_parallax.scroll_scale = Vector2(1.08, 0.0 if single_height else 1.0)
			fg_parallax.repeat_size = Vector2(TILE_WIDTH, 0.0)
			fg_parallax.repeat_times = horiz_repeats
			fg_parallax.scroll_offset = Vector2.ZERO


func _pick_variant_indexed(
	variants: Array[Texture2D],
	fallback: Texture2D,
	room_seed: int,
	salt: int = 0,
	variant_override: int = -1
) -> Texture2D:
	if variants.is_empty():
		return fallback
	if variant_override >= 0:
		var chosen_ov: Texture2D = variants[posmod(variant_override, variants.size())]
		return chosen_ov if chosen_ov != null else fallback
	return _pick_variant(variants, fallback, room_seed, salt)


func _pick_variant(
	variants: Array[Texture2D],
	fallback: Texture2D,
	room_seed: int,
	salt: int = 0
) -> Texture2D:
	if variants.is_empty():
		return fallback
	var idx: int = posmod(room_seed ^ salt, variants.size())
	var chosen: Texture2D = variants[idx]
	return chosen if chosen != null else fallback


func _on_time_phase_changed(phase: TimeManager.Phase) -> void:
	_apply_climate_color(phase, false)


func _on_nexus_restoration_completed() -> void:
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
	elif _pending_use_tint_override:
		target_color = _pending_tint_color
		current_climate_label = "SANCTUARY (#%s)" % _pending_tint_color.to_html(false).to_upper()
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
