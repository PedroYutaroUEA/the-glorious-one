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

var cycle_duration_sec: float = 420.0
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


func reset_state() -> void:
	is_running = false
	day_count = 1
	elapsed_time = 0.0
	var rain_changed: bool = is_raining
	is_raining = false
	var phase_did_change: bool = (current_phase != Phase.DAY)
	current_phase = Phase.DAY
	if rain_changed:
		rain_state_changed.emit(false)
	if phase_did_change:
		phase_changed.emit(current_phase)
	time_updated.emit(get_normalized_time(), current_phase)


func restore_state(saved_day_count: int, saved_phase: Phase, saved_elapsed: float) -> void:
	day_count = maxi(saved_day_count, 1)
	var max_elapsed: float = maxf(cycle_duration_sec - 0.001, 0.0)
	elapsed_time = clampf(saved_elapsed, 0.0, max_elapsed)
	# Ensure elapsed_time stays consistent with saved_phase
	var day_end: float = cycle_duration_sec * day_ratio
	if saved_phase == Phase.DAY and elapsed_time >= day_end:
		elapsed_time = 0.0
	elif saved_phase == Phase.NIGHT and elapsed_time < day_end:
		elapsed_time = day_end

	current_phase = saved_phase
	is_raining = (current_phase == Phase.NIGHT)
	rain_state_changed.emit(is_raining)
	phase_changed.emit(current_phase)
	time_updated.emit(get_normalized_time(), current_phase)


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
