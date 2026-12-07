extends Node

enum MessageType {
	DIALOG,
	HINT,
	WARNING,
	EVASION,
	SYSTEM_GLITCH,
}

enum GuideMode {
	PASSIVE,
	ALARMIST,
	INTERFERENCE,
	OFFLINE,
	HOSTILE,
}

signal message_requested(text: String, msg_type: MessageType, duration: float)
signal message_dismissed()
signal directional_hint_updated(active: bool, target_direction: Vector2, label: String)
signal signal_integrity_changed(integrity: float)
signal guide_mode_changed(new_mode: GuideMode)
signal evasion_triggered(question_id: StringName, evasive_response: String)
signal hostile_ui_requested(spawn_origin: Vector2)
signal guide_os_terminated()

var signal_integrity: float = 100.0
var current_mode: GuideMode = GuideMode.PASSIVE
var is_offline: bool = false
var is_terminated: bool = false

var _interference_clock: float = 0.0
var _directional_hint_active: bool = false
var _directional_hint_dir: Vector2 = Vector2.ZERO
var _directional_hint_label: String = ""


func _ready() -> void:
	TimeManager.phase_changed.connect(_on_time_phase_changed)
	GameState.room_changed.connect(_on_room_changed)


func _process(delta: float) -> void:
	if is_terminated or is_offline or current_mode != GuideMode.INTERFERENCE:
		return

	_interference_clock += delta
	var target_integrity: float = 57.5 + sin(_interference_clock * 2.4) * 12.5
	if absf(target_integrity - signal_integrity) >= 0.5:
		set_signal_integrity(target_integrity)


func push_message(
	text: String,
	msg_type: MessageType = MessageType.DIALOG,
	duration: float = 4.0
) -> void:
	if is_terminated:
		return
	if is_offline and msg_type != MessageType.SYSTEM_GLITCH:
		return
	message_requested.emit(text, msg_type, duration)


func push_warning(text: String, duration: float = 3.5) -> void:
	if is_terminated or is_offline:
		return
	if current_mode != GuideMode.HOSTILE:
		set_mode(GuideMode.ALARMIST)
	message_requested.emit(text, MessageType.WARNING, duration)


func dismiss_message() -> void:
	message_dismissed.emit()


func trigger_evasion(question_id: StringName, evasive_response: String) -> void:
	if is_terminated or is_offline:
		return
	evasion_triggered.emit(question_id, evasive_response)
	message_requested.emit(evasive_response, MessageType.EVASION, 4.0)


func set_directional_hint(
	active: bool,
	target_direction: Vector2 = Vector2.ZERO,
	label: String = ""
) -> void:
	if (is_terminated or is_offline) and active:
		return
	_directional_hint_active = active
	_directional_hint_dir = target_direction if active else Vector2.ZERO
	_directional_hint_label = label if active else ""
	directional_hint_updated.emit(active, target_direction, label)


func get_directional_hint_state() -> Dictionary:
	return {
		"active": _directional_hint_active,
		"dir_x": _directional_hint_dir.x,
		"dir_y": _directional_hint_dir.y,
		"label": _directional_hint_label,
	}


func restore_directional_hint(active: bool, target_direction: Vector2, label: String) -> void:
	if is_terminated or is_offline or current_mode == GuideMode.HOSTILE:
		_directional_hint_active = false
		_directional_hint_dir = Vector2.ZERO
		_directional_hint_label = ""
		directional_hint_updated.emit(false, Vector2.ZERO, "")
		return
	_directional_hint_active = active
	_directional_hint_dir = target_direction if active else Vector2.ZERO
	_directional_hint_label = label if active else ""
	directional_hint_updated.emit(_directional_hint_active, _directional_hint_dir, _directional_hint_label)


func set_signal_integrity(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 100.0)
	if is_equal_approx(clamped, signal_integrity):
		return
	signal_integrity = clamped
	signal_integrity_changed.emit(signal_integrity)


func set_mode(new_mode: GuideMode) -> void:
	if new_mode == current_mode:
		return
	current_mode = new_mode
	is_offline = (current_mode == GuideMode.OFFLINE)
	guide_mode_changed.emit(current_mode)


func trigger_hostile_mode(spawn_origin: Vector2 = Vector2.ZERO) -> void:
	if is_terminated:
		return
	is_offline = false
	set_signal_integrity(100.0)
	set_mode(GuideMode.HOSTILE)
	hostile_ui_requested.emit(spawn_origin)


func terminate_guide_os() -> void:
	if is_terminated:
		return
	is_terminated = true
	set_directional_hint(false)
	dismiss_message()
	set_signal_integrity(0.0)
	set_mode(GuideMode.OFFLINE)
	guide_os_terminated.emit()


func reset_state() -> void:
	is_terminated = false
	is_offline = false
	_interference_clock = 0.0
	current_mode = GuideMode.PASSIVE
	signal_integrity = 100.0
	set_directional_hint(false)
	dismiss_message()
	signal_integrity_changed.emit(signal_integrity)
	guide_mode_changed.emit(current_mode)


func restore_state(
	saved_terminated: bool,
	saved_mode: GuideMode,
	saved_integrity: float
) -> void:
	_interference_clock = 0.0
	is_terminated = saved_terminated
	if is_terminated:
		current_mode = GuideMode.OFFLINE
		is_offline = true
		signal_integrity = 0.0
		set_directional_hint(false)
		dismiss_message()
		signal_integrity_changed.emit(signal_integrity)
		guide_mode_changed.emit(current_mode)
		guide_os_terminated.emit()
		return

	current_mode = saved_mode
	is_offline = (current_mode == GuideMode.OFFLINE)
	signal_integrity = clampf(saved_integrity, 0.0, 100.0)
	signal_integrity_changed.emit(signal_integrity)
	guide_mode_changed.emit(current_mode)


func _on_time_phase_changed(phase: TimeManager.Phase) -> void:
	if is_terminated or current_mode == GuideMode.HOSTILE:
		return
	if GameState.current_sector == GameState.SectorId.HIDDEN_TERMINAL:
		return

	if phase == TimeManager.Phase.NIGHT:
		_interference_clock = 0.0
		set_mode(GuideMode.INTERFERENCE)
		set_signal_integrity(60.0)
	else:
		set_mode(GuideMode.PASSIVE)
		set_signal_integrity(100.0)


func _on_room_changed(_room_id: StringName, sector: GameState.SectorId, _room_bounds: Rect2) -> void:
	if is_terminated or current_mode == GuideMode.HOSTILE:
		return

	if sector == GameState.SectorId.HIDDEN_TERMINAL:
		set_directional_hint(false)
		set_signal_integrity(0.0)
		set_mode(GuideMode.OFFLINE)
	elif is_offline:
		if TimeManager.is_night():
			set_mode(GuideMode.INTERFERENCE)
			set_signal_integrity(60.0)
		else:
			set_mode(GuideMode.PASSIVE)
			set_signal_integrity(100.0)
