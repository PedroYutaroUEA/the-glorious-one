extends Node

enum Phase {
	DAY,
	NIGHT,
}

signal day_started(day_count: int)
signal night_started(day_count: int)
signal phase_changed(phase: Phase)
signal time_updated(normalized_time: float, phase: Phase)
signal rain_state_changed(is_raining: bool)

var cycle_duration_sec: float = 180.0
var day_ratio: float = 0.6
var elapsed_time: float = 0.0
var day_count: int = 1
var current_phase: Phase = Phase.DAY
var is_raining: bool = false
var is_running: bool = false


func _process(delta: float) -> void:
	if not is_running or cycle_duration_sec <= 0.0:
		return

	elapsed_time += delta
	while elapsed_time >= cycle_duration_sec:
		elapsed_time -= cycle_duration_sec
		day_count += 1

	var normalized: float = get_normalized_time()
	var target_phase: Phase = Phase.DAY if normalized < day_ratio else Phase.NIGHT
	if target_phase != current_phase:
		_apply_phase(target_phase)

	time_updated.emit(normalized, current_phase)


func start_cycle() -> void:
	is_running = true


func pause_cycle() -> void:
	is_running = false


func set_phase(phase: Phase) -> void:
	if phase == Phase.DAY:
		elapsed_time = 0.0
	else:
		elapsed_time = cycle_duration_sec * day_ratio

	if phase != current_phase:
		_apply_phase(phase)
	time_updated.emit(get_normalized_time(), current_phase)


func is_night() -> bool:
	return current_phase == Phase.NIGHT


func get_normalized_time() -> float:
	if cycle_duration_sec <= 0.0:
		return 0.0
	return clampf(elapsed_time / cycle_duration_sec, 0.0, 1.0)


func _apply_phase(new_phase: Phase) -> void:
	current_phase = new_phase
	var should_rain: bool = (current_phase == Phase.NIGHT)
	if should_rain != is_raining:
		is_raining = should_rain
		rain_state_changed.emit(is_raining)

	phase_changed.emit(current_phase)
	if current_phase == Phase.DAY:
		day_started.emit(day_count)
	else:
		night_started.emit(day_count)
