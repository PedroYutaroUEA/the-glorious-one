class_name RoomCamera
extends Camera2D

signal transition_started(new_bounds: Rect2)
signal transition_finished(new_bounds: Rect2)

@export var follow_target: Node2D = null
@export var transition_duration: float = 0.15
@export var follow_smooth_speed: float = 10.0

var _current_bounds: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)
var _is_transitioning: bool = false
var _has_initialized: bool = false
var _static_framing: bool = false
var _next_room_snap_instant: bool = false
var _transition_tween: Tween = null


func _ready() -> void:
	position_smoothing_enabled = false
	GameState.room_changed.connect(_on_room_changed)


func _process(delta: float) -> void:
	if _is_transitioning or not _has_initialized:
		return

	var target_pos: Vector2 = _compute_clamped_position(_current_bounds)
	if global_position.distance_squared_to(target_pos) > 0.01:
		var weight: float = 1.0 - exp(-follow_smooth_speed * delta)
		global_position = global_position.lerp(target_pos, weight)
	else:
		global_position = target_pos


func snap_to_bounds(bounds: Rect2, instant: bool = false) -> void:
	_current_bounds = bounds
	_has_initialized = true
	var target_pos: Vector2 = _compute_clamped_position(bounds)

	if _transition_tween != null and _transition_tween.is_valid():
		_transition_tween.kill()

	if instant or transition_duration <= 0.0:
		_is_transitioning = false
		global_position = target_pos
		force_update_scroll()
		transition_finished.emit(bounds)
		return

	_is_transitioning = true
	transition_started.emit(bounds)
	_transition_tween = create_tween()
	_transition_tween.tween_property(self, "global_position", target_pos, transition_duration)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_OUT)
	_transition_tween.tween_callback(_on_transition_complete)


func is_transitioning() -> bool:
	return _is_transitioning


func set_static_framing(enabled: bool) -> void:
	_static_framing = enabled


func is_static_framing() -> bool:
	return _static_framing


func request_instant_next_snap() -> void:
	_next_room_snap_instant = true


func _compute_clamped_position(bounds: Rect2) -> Vector2:
	if _static_framing:
		return bounds.get_center()

	var viewport_size: Vector2 = get_viewport_rect().size
	var safe_zoom: Vector2 = Vector2(maxf(zoom.x, 0.01), maxf(zoom.y, 0.01))
	var half_view: Vector2 = (viewport_size * 0.5) / safe_zoom
	var desired: Vector2 = follow_target.global_position if follow_target != null else bounds.get_center()

	var min_x: float = bounds.position.x + half_view.x
	var max_x: float = bounds.end.x - half_view.x
	var min_y: float = bounds.position.y + half_view.y
	var max_y: float = bounds.end.y - half_view.y

	var clamped_x: float = bounds.get_center().x if min_x >= max_x else clampf(desired.x, min_x, max_x)
	var clamped_y: float = bounds.get_center().y if min_y >= max_y else clampf(desired.y, min_y, max_y)
	return Vector2(clamped_x, clamped_y)


func _on_room_changed(_room_id: StringName, _sector: GameState.SectorId, room_bounds: Rect2) -> void:
	var instant: bool = (not _has_initialized) or _next_room_snap_instant
	_next_room_snap_instant = false
	snap_to_bounds(room_bounds, instant)


func _on_transition_complete() -> void:
	_is_transitioning = false
	global_position = _compute_clamped_position(_current_bounds)
	transition_finished.emit(_current_bounds)
