class_name WaterDripHazard
extends Node2D

const SFX_DRIP_SPLASH: AudioStream = preload("res://assets/audio/sfx/sfx_drip_splash.wav")

@export var cycle_period_sec: float = 2.2
@export var telegraph_sec: float = 0.65
@export var phase_offset_sec: float = 0.0
@export var fall_speed: float = 215.0
@export var max_fall_distance: float = 420.0
@export var drip_damage: float = 16.0

@onready var _nozzle_light: ColorRect = $NozzleLight
@onready var _drop_node: Node2D = $DropNode
@onready var _drop_core: ColorRect = $DropNode/DropCore
@onready var _drop_hitbox: Area2D = $DropNode/DropHitbox
@onready var _drop_shape: CollisionShape2D = $DropNode/DropHitbox/CollisionShape2D
@onready var _floor_ray: RayCast2D = $FloorRay
@onready var _splash_ring: ColorRect = $SplashRing

var _is_falling: bool = false
var _is_telegraphing: bool = false
var _cycle_timer: float = 0.0
var _fall_y: float = 0.0
var _floor_dist: float = 128.0
var _splash_timer: float = 0.0
var _drip_sfx: AudioStreamPlayer2D = null


func _ready() -> void:
	add_to_group(&"drip_hazards")
	_drop_hitbox.collision_layer = 0
	_drop_hitbox.collision_mask = 2
	_drop_hitbox.monitorable = false
	_drop_hitbox.body_entered.connect(_on_drop_body_entered)

	_floor_ray.collision_mask = 1
	_floor_ray.target_position = Vector2(0.0, max_fall_distance)
	_floor_ray.force_raycast_update()
	if _floor_ray.is_colliding():
		_floor_dist = maxf(_floor_ray.get_collision_point().y - global_position.y - 2.0, 24.0)
	else:
		_floor_dist = 144.0

	_drip_sfx = AudioStreamPlayer2D.new()
	_drip_sfx.name = "DripSfxPlayer"
	_drip_sfx.bus = &"SFX"
	_drip_sfx.stream = SFX_DRIP_SPLASH
	_drip_sfx.volume_db = -9.0
	_drip_sfx.max_distance = 380.0
	add_child(_drip_sfx)

	_cycle_timer = fmod(maxf(phase_offset_sec, 0.0), maxf(cycle_period_sec, 0.5))
	_set_drop_active(false)
	_splash_ring.visible = false


func _physics_process(delta: float) -> void:
	if _splash_timer > 0.0:
		_splash_timer = maxf(_splash_timer - delta, 0.0)
		_splash_ring.modulate.a = clampf(_splash_timer / 0.22, 0.0, 1.0)
		if _splash_timer <= 0.0:
			_splash_ring.visible = false

	if _is_falling:
		_fall_y += fall_speed * delta
		_drop_node.position.y = _fall_y
		for body: Node2D in _drop_hitbox.get_overlapping_bodies():
			_on_drop_body_entered(body)
			if not _is_falling:
				return
		if _fall_y >= _floor_dist:
			_trigger_splash(_floor_dist)
			_is_falling = false
			_set_drop_active(false)
			_cycle_timer = 0.0
		return

	_cycle_timer += delta
	var wait_time: float = maxf(cycle_period_sec - telegraph_sec, 0.25)
	if _cycle_timer >= wait_time:
		_is_telegraphing = true
		var tele_u: float = clampf((_cycle_timer - wait_time) / maxf(telegraph_sec, 0.1), 0.0, 1.0)
		_nozzle_light.color = Color(0.36, 0.95, 1.0, 0.45 + 0.55 * tele_u)
		_drop_node.visible = true
		_drop_node.position = Vector2(0.0, 6.0 + tele_u * 4.0)
		_drop_core.scale = Vector2(1.0, 0.65 + 0.5 * tele_u)
		if _cycle_timer >= cycle_period_sec:
			_is_telegraphing = false
			_is_falling = true
			_fall_y = 10.0
			_drop_node.position = Vector2(0.0, _fall_y)
			_drop_core.scale = Vector2(1.0, 1.35)
			_set_drop_active(true)
	else:
		_is_telegraphing = false
		_nozzle_light.color = Color(0.24, 0.55, 0.68, 0.35)
		_drop_node.visible = false


func _set_drop_active(active: bool) -> void:
	_drop_node.visible = active
	_drop_hitbox.set_deferred(&"monitoring", active)
	_drop_shape.set_deferred(&"disabled", not active)


func _on_drop_body_entered(body: Node2D) -> void:
	if not _is_falling or body == null or not body.is_in_group(&"player"):
		return
	if body.has_method(&"apply_instant_damage"):
		body.call(&"apply_instant_damage", drip_damage, &"water")
	_trigger_splash(_fall_y)
	_is_falling = false
	_set_drop_active(false)
	_cycle_timer = 0.0


func _trigger_splash(impact_y: float) -> void:
	_splash_ring.position = Vector2(-6.0, impact_y - 2.0)
	_splash_ring.visible = true
	_splash_ring.modulate.a = 1.0
	_splash_timer = 0.22
	if _drip_sfx != null and _is_audible_in_view():
		_drip_sfx.pitch_scale = randf_range(0.92, 1.12)
		_drip_sfx.play()


func _is_audible_in_view() -> bool:
	if not is_inside_tree():
		return false
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var active_cam: Camera2D = vp.get_camera_2d()
	if active_cam == null:
		return false
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return false
	var safe_zoom: Vector2 = Vector2(maxf(active_cam.zoom.x, 0.01), maxf(active_cam.zoom.y, 0.01))
	var half_view: Vector2 = (vp_size * 0.5) / safe_zoom
	var cam_center: Vector2 = active_cam.get_screen_center_position()
	var view_rect: Rect2 = Rect2(cam_center - half_view - Vector2(36.0, 36.0), half_view * 2.0 + Vector2(72.0, 72.0))
	return view_rect.has_point(global_position)
