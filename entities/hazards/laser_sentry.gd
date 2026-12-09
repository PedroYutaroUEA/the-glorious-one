class_name LaserSentry
extends Node2D

enum State {
	IDLE,
	AIM,
	FIRE,
	DISABLED,
}

signal state_changed(new_state: State)

const SFX_LASER_CHARGE: AudioStream = preload("res://assets/audio/sfx/sfx_laser_charge.wav")
const SFX_LASER_FIRE: AudioStream = preload("res://assets/audio/sfx/sfx_laser_fire.wav")
const SFX_LASER_DISABLE: AudioStream = preload("res://assets/audio/sfx/sfx_laser_disable.wav")

@export var idle_duration: float = 1.5
@export var aim_duration: float = 0.8
@export var fire_duration: float = 1.0
@export var disabled_duration: float = 3.0
@export var phase_offset_sec: float = 0.0
@export var max_beam_length: float = 1000.0
@export var beam_damage: float = 35.0
@export var beam_direction: Vector2 = Vector2.DOWN

@onready var _body_sprite: AnimatedSprite2D = $BodySprite
@onready var _disabled_sparks: AnimatedSprite2D = $DisabledSparks
@onready var _beam_ray: RayCast2D = $BeamRay
@onready var _aim_line: Line2D = $AimLine
@onready var _beam_line: Line2D = $BeamLine
@onready var _beam_hitbox: Area2D = $BeamHitbox
@onready var _beam_shape: CollisionShape2D = $BeamHitbox/CollisionShape2D
@onready var _impact_vfx: AnimatedSprite2D = $ImpactVFX

var current_state: State = State.IDLE
var _state_timer: float = 0.0
var _muzzle_origin: Vector2 = Vector2(0.0, 6.0)
var _permanently_disabled: bool = false
var _sentry_sfx: AudioStreamPlayer2D = null
var _suppress_state_sfx: bool = false


func _ready() -> void:
	add_to_group(&"laser_sentries")
	var dir: Vector2 = beam_direction.normalized()
	if dir.is_zero_approx():
		dir = Vector2.DOWN
	beam_direction = dir

	var rect: RectangleShape2D = _beam_shape.shape as RectangleShape2D
	if rect != null:
		_beam_shape.shape = rect.duplicate() as RectangleShape2D

	_beam_hitbox.collision_layer = 0
	_beam_hitbox.monitorable = false
	_beam_ray.position = _muzzle_origin
	_beam_ray.target_position = beam_direction * max_beam_length

	_setup_audio_player()
	_suppress_state_sfx = true
	_enter_state(State.IDLE)
	if phase_offset_sec > 0.0:
		_advance_cycle_offset(phase_offset_sec)
	_suppress_state_sfx = false


func _physics_process(delta: float) -> void:
	if _permanently_disabled:
		return

	_state_timer -= delta
	if _state_timer <= 0.0:
		_advance_to_next_state()

	if current_state == State.AIM or current_state == State.FIRE:
		_update_beam_geometry()

	if current_state == State.FIRE:
		_apply_beam_damage()


func receive_correction_pulse(_origin: Vector2) -> void:
	if _permanently_disabled:
		return
	_play_sentry_sfx(SFX_LASER_DISABLE, -2.5)
	_enter_state(State.DISABLED)


func is_permanently_disabled() -> bool:
	return _permanently_disabled


func set_permanently_disabled(disabled: bool) -> void:
	_permanently_disabled = disabled
	if _permanently_disabled:
		_enter_state(State.DISABLED)
		_state_timer = 0.0
		_disabled_sparks.visible = false
		_disabled_sparks.stop()


func get_persistent_id() -> StringName:
	var parent_cursor: Node = get_parent()
	while parent_cursor != null:
		if parent_cursor is BaseRoom:
			var room: BaseRoom = parent_cursor as BaseRoom
			return StringName("%s:%s" % [String(room.room_id), name])
		parent_cursor = parent_cursor.get_parent()
	return StringName(name)


func export_state() -> Dictionary:
	return {
		"state": int(current_state),
		"state_timer": maxf(_state_timer, 0.0),
		"permanently_disabled": _permanently_disabled,
	}


func restore_state(state: Dictionary) -> void:
	if bool(state.get("permanently_disabled", false)):
		set_permanently_disabled(true)
		return
	_permanently_disabled = false
	var raw_state: int = int(state.get("state", State.IDLE))
	var clamped_state: State = clampi(raw_state, State.IDLE, State.DISABLED) as State
	_suppress_state_sfx = true
	_enter_state(clamped_state)
	_suppress_state_sfx = false
	var max_dur: float = _get_duration_for_state(clamped_state)
	_state_timer = clampf(float(state.get("state_timer", max_dur)), 0.01, maxf(max_dur, 0.01))


func _get_duration_for_state(st: State) -> float:
	match st:
		State.IDLE:
			return idle_duration
		State.AIM:
			return aim_duration
		State.FIRE:
			return fire_duration
		State.DISABLED:
			return disabled_duration
	return idle_duration


func _advance_cycle_offset(offset: float) -> void:
	var remaining: float = offset
	while remaining > 0.0:
		if remaining < _state_timer:
			_state_timer -= remaining
			return
		remaining -= _state_timer
		_advance_to_next_state()


func _advance_to_next_state() -> void:
	match current_state:
		State.IDLE:
			_enter_state(State.AIM)
		State.AIM:
			_enter_state(State.FIRE)
		State.FIRE, State.DISABLED:
			_enter_state(State.IDLE)


func _enter_state(new_state: State) -> void:
	current_state = new_state
	match current_state:
		State.IDLE:
			_state_timer = idle_duration
			_body_sprite.play(&"idle")
			_disabled_sparks.visible = false
			_disabled_sparks.stop()
			_aim_line.visible = false
			_beam_line.visible = false
			_impact_vfx.visible = false
			_impact_vfx.stop()
			_beam_hitbox.set_deferred(&"monitoring", false)
			_beam_shape.set_deferred(&"disabled", true)
		State.AIM:
			_state_timer = aim_duration
			_body_sprite.play(&"aim")
			_disabled_sparks.visible = false
			_aim_line.visible = true
			_beam_line.visible = false
			_impact_vfx.visible = false
			_beam_hitbox.set_deferred(&"monitoring", false)
			_beam_shape.set_deferred(&"disabled", true)
			_update_beam_geometry()
			if not _suppress_state_sfx and _is_audible_in_view():
				_play_sentry_sfx(SFX_LASER_CHARGE, -5.5)
		State.FIRE:
			_state_timer = fire_duration
			_body_sprite.play(&"fire")
			_disabled_sparks.visible = false
			_aim_line.visible = false
			_beam_line.visible = true
			_beam_shape.disabled = false
			_beam_hitbox.monitoring = true
			_update_beam_geometry()
			if not _suppress_state_sfx and _is_audible_in_view():
				_play_sentry_sfx(SFX_LASER_FIRE, -4.0)
		State.DISABLED:
			_state_timer = disabled_duration
			_body_sprite.play(&"disabled")
			_disabled_sparks.visible = true
			_disabled_sparks.play(&"sparks")
			_aim_line.visible = false
			_beam_line.visible = false
			_impact_vfx.visible = false
			_impact_vfx.stop()
			_beam_hitbox.set_deferred(&"monitoring", false)
			_beam_shape.set_deferred(&"disabled", true)

	state_changed.emit(current_state)


func _update_beam_geometry() -> void:
	_beam_ray.force_raycast_update()
	var hit_end: Vector2 = _muzzle_origin + beam_direction * max_beam_length
	var has_hit: bool = _beam_ray.is_colliding()
	if has_hit:
		hit_end = to_local(_beam_ray.get_collision_point())

	var beam_vec: Vector2 = hit_end - _muzzle_origin
	var beam_len: float = maxf(beam_vec.length(), 4.0)

	_aim_line.points = PackedVector2Array([_muzzle_origin, hit_end])
	_beam_line.points = PackedVector2Array([_muzzle_origin, hit_end])

	_beam_hitbox.position = _muzzle_origin + beam_direction * (beam_len * 0.5)
	_beam_hitbox.rotation = beam_direction.angle() - PI * 0.5
	var rect: RectangleShape2D = _beam_shape.shape as RectangleShape2D
	if rect != null:
		rect.size = Vector2(6.0, beam_len)

	if current_state == State.FIRE and has_hit:
		_impact_vfx.position = hit_end
		if not _impact_vfx.visible:
			_impact_vfx.visible = true
			_impact_vfx.play(&"impact")
	else:
		_impact_vfx.visible = false


func _apply_beam_damage() -> void:
	if current_state != State.FIRE or not _beam_line.visible or not _beam_hitbox.monitoring:
		return
	for body: Node2D in _beam_hitbox.get_overlapping_bodies():
		if body.has_method(&"apply_instant_damage"):
			body.call(&"apply_instant_damage", beam_damage, &"laser")


func _setup_audio_player() -> void:
	_sentry_sfx = AudioStreamPlayer2D.new()
	_sentry_sfx.name = "SentrySfxPlayer"
	_sentry_sfx.bus = &"SFX"
	_sentry_sfx.max_distance = 480.0
	_sentry_sfx.attenuation = 1.6
	add_child(_sentry_sfx)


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
	var view_rect: Rect2 = Rect2(cam_center - half_view - Vector2(48.0, 48.0), half_view * 2.0 + Vector2(96.0, 96.0))
	return view_rect.has_point(global_position)


func _play_sentry_sfx(stream: AudioStream, vol_db: float) -> void:
	if _sentry_sfx == null or stream == null:
		return
	_sentry_sfx.stream = stream
	_sentry_sfx.volume_db = vol_db
	_sentry_sfx.play()
