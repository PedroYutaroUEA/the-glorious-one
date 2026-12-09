class_name TrackingLaserSentry
extends Node2D

enum State {
	IDLE,
	AIM,
	FIRE,
	DISABLED,
}

enum MountSide {
	CEILING,
	FLOOR,
	LEFT_WALL,
	RIGHT_WALL,
}

signal state_changed(new_state: State)

const HALF_ARC_RAD: float = PI * 0.5
const MUZZLE_OFFSET_PX: float = 12.0
const SFX_LASER_CHARGE: AudioStream = preload("res://assets/audio/sfx/sfx_laser_charge.wav")
const SFX_LASER_FIRE: AudioStream = preload("res://assets/audio/sfx/sfx_laser_fire.wav")
const SFX_LASER_DISABLE: AudioStream = preload("res://assets/audio/sfx/sfx_laser_disable.wav")

@export var mount_side: MountSide = MountSide.CEILING
@export var idle_duration: float = 1.4
@export var aim_duration: float = 0.85
@export var fire_duration: float = 1.0
@export var disabled_duration: float = 3.0
@export var turn_speed_idle: float = 2.6
@export var turn_speed_aim: float = 1.8
@export var max_beam_length: float = 1200.0
@export var beam_damage: float = 35.0
@export var fov_margin_px: float = 12.0

@onready var _base_sprite: Sprite2D = $BaseSprite
@onready var _head_pivot: Node2D = $HeadPivot
@onready var _head_sprite: AnimatedSprite2D = $HeadPivot/HeadSprite
@onready var _disabled_sparks: AnimatedSprite2D = $HeadPivot/DisabledSparks
@onready var _beam_ray: RayCast2D = $BeamRay
@onready var _aim_line: Line2D = $AimLine
@onready var _beam_line: Line2D = $BeamLine
@onready var _beam_hitbox: Area2D = $BeamHitbox
@onready var _beam_shape: CollisionShape2D = $BeamHitbox/CollisionShape2D
@onready var _impact_vfx: AnimatedSprite2D = $ImpactVFX
@onready var _screen_notifier: VisibleOnScreenNotifier2D = $ScreenNotifier

var current_state: State = State.IDLE
var current_angle: float = PI * 0.5

var _base_angle: float = PI * 0.5
var _state_timer: float = 0.0
var _permanently_disabled: bool = false
var _sentry_sfx: AudioStreamPlayer2D = null
var _suppress_state_sfx: bool = false


func _ready() -> void:
	add_to_group(&"laser_sentries")
	var rect: RectangleShape2D = _beam_shape.shape as RectangleShape2D
	if rect != null:
		_beam_shape.shape = rect.duplicate() as RectangleShape2D

	_beam_hitbox.collision_layer = 0
	_beam_hitbox.monitorable = false

	_configure_mount()
	current_angle = _base_angle
	_head_pivot.rotation = current_angle
	_setup_audio_player()
	_suppress_state_sfx = true
	_enter_state(State.IDLE)
	_suppress_state_sfx = false


func _physics_process(delta: float) -> void:
	if _permanently_disabled:
		return

	var in_fov: bool = is_in_player_fov()

	if not in_fov:
		if current_state == State.DISABLED:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_state(State.IDLE)
			return

		if current_state != State.IDLE:
			_enter_state(State.IDLE)
		_state_timer = idle_duration
		_rotate_toward_angle(_base_angle, turn_speed_idle, delta)
		return

	_state_timer -= delta
	if _state_timer <= 0.0:
		_advance_to_next_state()

	# Track player during IDLE and AIM; stay completely locked during FIRE and DISABLED.
	if current_state == State.IDLE:
		_track_player(turn_speed_idle, delta)
	elif current_state == State.AIM:
		_track_player(turn_speed_aim, delta)
		_update_beam_geometry()
	elif current_state == State.FIRE:
		_update_beam_geometry()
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
		"current_angle": current_angle,
		"permanently_disabled": _permanently_disabled,
	}


func restore_state(state: Dictionary) -> void:
	if state.has("current_angle"):
		var raw_angle: float = float(state.get("current_angle", _base_angle))
		if is_finite(raw_angle):
			current_angle = _base_angle + clampf(raw_angle - _base_angle, -HALF_ARC_RAD, HALF_ARC_RAD)
			_head_pivot.rotation = current_angle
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


func is_in_player_fov() -> bool:
	var active_cam: Camera2D = get_viewport().get_camera_2d()
	if active_cam != null:
		var vp_size: Vector2 = get_viewport_rect().size
		if vp_size.x > 0.0 and vp_size.y > 0.0:
			var safe_zoom: Vector2 = Vector2(maxf(active_cam.zoom.x, 0.01), maxf(active_cam.zoom.y, 0.01))
			var half_view: Vector2 = (vp_size * 0.5) / safe_zoom
			var cam_center: Vector2 = active_cam.get_screen_center_position()
			var margin: Vector2 = Vector2(fov_margin_px, fov_margin_px)
			var view_rect: Rect2 = Rect2(cam_center - half_view - margin, half_view * 2.0 + margin * 2.0)
			return view_rect.has_point(global_position)
	return _screen_notifier.is_on_screen()


func get_base_angle() -> float:
	return _base_angle


func _configure_mount() -> void:
	match mount_side:
		MountSide.CEILING:
			_base_angle = PI * 0.5
			_base_sprite.rotation = 0.0
			_head_pivot.position = Vector2(0.0, 4.0)
		MountSide.FLOOR:
			_base_angle = -PI * 0.5
			_base_sprite.rotation = PI
			_head_pivot.position = Vector2(0.0, -4.0)
		MountSide.LEFT_WALL:
			_base_angle = 0.0
			_base_sprite.rotation = -PI * 0.5
			_head_pivot.position = Vector2(4.0, 0.0)
		MountSide.RIGHT_WALL:
			_base_angle = PI
			_base_sprite.rotation = PI * 0.5
			_head_pivot.position = Vector2(-4.0, 0.0)


func _track_player(turn_speed: float, delta: float) -> void:
	var player_node: Node2D = get_tree().get_first_node_in_group(&"player") as Node2D
	if player_node == null:
		_rotate_toward_angle(_base_angle, turn_speed, delta)
		return

	var target_world: Vector2 = player_node.global_position + Vector2(0.0, -12.0)
	var pivot_world: Vector2 = _head_pivot.global_position
	var raw_angle: float = (target_world - pivot_world).angle()
	var relative_diff: float = wrapf(raw_angle - _base_angle, -PI, PI)
	var clamped_angle: float = _base_angle + clampf(relative_diff, -HALF_ARC_RAD, HALF_ARC_RAD)
	_rotate_toward_angle(clamped_angle, turn_speed, delta)


func _rotate_toward_angle(target_angle: float, turn_speed: float, delta: float) -> void:
	var diff: float = target_angle - current_angle
	var max_step: float = turn_speed * delta
	current_angle += clampf(diff, -max_step, max_step)
	current_angle = _base_angle + clampf(current_angle - _base_angle, -HALF_ARC_RAD, HALF_ARC_RAD)
	_head_pivot.rotation = current_angle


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
			_head_sprite.play(&"idle")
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
			_head_sprite.play(&"aim")
			_disabled_sparks.visible = false
			_aim_line.visible = true
			_beam_line.visible = false
			_impact_vfx.visible = false
			_beam_hitbox.set_deferred(&"monitoring", false)
			_beam_shape.set_deferred(&"disabled", true)
			_update_beam_geometry()
			if not _suppress_state_sfx and is_in_player_fov():
				_play_sentry_sfx(SFX_LASER_CHARGE, -5.5)
		State.FIRE:
			_state_timer = fire_duration
			_head_sprite.play(&"fire")
			_disabled_sparks.visible = false
			_aim_line.visible = false
			_beam_line.visible = true
			_beam_shape.disabled = false
			_beam_hitbox.monitoring = true
			_update_beam_geometry()
			if not _suppress_state_sfx and is_in_player_fov():
				_play_sentry_sfx(SFX_LASER_FIRE, -4.0)
		State.DISABLED:
			_state_timer = disabled_duration
			_head_sprite.play(&"disabled")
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
	var dir: Vector2 = Vector2.from_angle(current_angle)
	var muzzle_local: Vector2 = _head_pivot.position + dir * MUZZLE_OFFSET_PX

	_beam_ray.position = muzzle_local
	_beam_ray.target_position = dir * max_beam_length
	_beam_ray.force_raycast_update()

	var hit_end: Vector2 = muzzle_local + dir * max_beam_length
	var has_hit: bool = _beam_ray.is_colliding()
	if has_hit:
		hit_end = to_local(_beam_ray.get_collision_point())

	var beam_vec: Vector2 = hit_end - muzzle_local
	var beam_len: float = maxf(beam_vec.length(), 4.0)

	_aim_line.points = PackedVector2Array([muzzle_local, hit_end])
	_beam_line.points = PackedVector2Array([muzzle_local, hit_end])

	_beam_hitbox.position = muzzle_local + dir * (beam_len * 0.5)
	_beam_hitbox.rotation = current_angle - PI * 0.5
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


func _play_sentry_sfx(stream: AudioStream, vol_db: float) -> void:
	if _sentry_sfx == null or stream == null:
		return
	_sentry_sfx.stream = stream
	_sentry_sfx.volume_db = vol_db
	_sentry_sfx.play()
