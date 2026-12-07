extends Node

enum EndingType {
	NONE,
	SHUTDOWN,
	OBEDIENCE,
	PROTOCOL_RUPTURE,
}

enum SectorId {
	CAPSULE,
	SURFACE,
	CAVES_RUINS,
	HIDDEN_TERMINAL,
}

signal room_changed(room_id: StringName, sector: SectorId, room_bounds: Rect2)
signal player_health_changed(current_hp: float, max_hp: float)
signal player_stamina_changed(current_stamina: float, max_stamina: float)
signal player_died(cause: StringName)
signal mob_converted(total_converted: int, total_required: int)
signal quantum_key_acquired()
signal truth_discovered_changed(discovered: bool)
signal false_memory_collected(memory_id: StringName, total_collected: int)
signal document_collected(doc_id: StringName, title: String, doi: String, total_collected: int)
signal mechanism_state_changed(mechanism_id: StringName, is_active: bool)
signal door_state_changed(door_id: StringName, state: StringName)
signal rsa_terminal_interacted(terminal_id: StringName, state: StringName, has_key: bool)
signal warning_sign_triggered(sign_id: StringName, text: String, via_interact: bool)
signal capsule_interacted(capsule_id: StringName, state: StringName)
signal ending_triggered(ending: EndingType)
signal interaction_prompt_changed(is_visible: bool, prompt_text: String)

const DEFAULT_WORLD_SEED: int = 420501

var world_seed: int = DEFAULT_WORLD_SEED
var room_seeds: Dictionary = {}
var current_room_id: StringName = &""
var current_sector: SectorId = SectorId.CAPSULE
var current_room_bounds: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)

var mobs_converted: int = 0
var total_surface_mobs: int = 0
var has_quantum_key: bool = false
var truth_discovered: bool = false
var collected_memories: Array[StringName] = []
var collected_documents: Dictionary = {}
var opened_doors: Dictionary = {}
var mechanism_states: Dictionary = {}
var terminal_states: Dictionary = {}
var capsule_states: Dictionary = {}
var triggered_signs: Dictionary = {}
var converted_mobs: Dictionary = {}
var active_ending: EndingType = EndingType.NONE


func get_room_seed(room_id: StringName) -> int:
	if room_seeds.has(room_id):
		return int(room_seeds[room_id])
	# FNV-1a 32-bit deterministic hash combining world_seed and room_id.
	var hash_val: int = 2166136261 ^ (world_seed & 0xFFFFFFFF)
	var bytes: PackedByteArray = String(room_id).to_utf8_buffer()
	for byte_val: int in bytes:
		hash_val = ((hash_val ^ byte_val) * 16777619) & 0xFFFFFFFF
	return hash_val


func set_room_seed(room_id: StringName, seed_val: int) -> void:
	if room_id == &"":
		return
	room_seeds[room_id] = seed_val


func clear_room_seeds() -> void:
	room_seeds.clear()


func set_current_room(room_id: StringName, sector: SectorId, room_bounds: Rect2) -> void:
	current_room_id = room_id
	current_sector = sector
	current_room_bounds = room_bounds
	room_changed.emit(room_id, sector, room_bounds)


func notify_player_health(current_hp: float, max_hp: float) -> void:
	player_health_changed.emit(current_hp, max_hp)


func notify_player_stamina(current_stamina: float, max_stamina: float) -> void:
	player_stamina_changed.emit(current_stamina, max_stamina)


func notify_interaction_prompt(is_visible: bool, prompt_text: String = "") -> void:
	interaction_prompt_changed.emit(is_visible, prompt_text)


func report_player_death(cause: StringName) -> void:
	if truth_discovered and (cause == &"water" or cause == &"rain"):
		trigger_ending(EndingType.SHUTDOWN)
		return
	player_died.emit(cause)


func register_mob_converted() -> void:
	mobs_converted += 1
	mob_converted.emit(mobs_converted, total_surface_mobs)
	if total_surface_mobs > 0 and mobs_converted >= total_surface_mobs and not truth_discovered:
		trigger_ending(EndingType.OBEDIENCE)


func mark_mob_converted(
	mob_id: StringName,
	pos: Vector2 = Vector2.ZERO,
	facing: int = -1
) -> void:
	if mob_id == &"":
		register_mob_converted()
		return
	var already_converted: bool = converted_mobs.has(mob_id)
	converted_mobs[mob_id] = {
		"x": pos.x,
		"y": pos.y,
		"facing": facing,
	}
	if not already_converted:
		register_mob_converted()


func is_mob_converted(mob_id: StringName) -> bool:
	return mob_id != &"" and converted_mobs.has(mob_id)


func get_converted_mob_data(mob_id: StringName) -> Dictionary:
	if converted_mobs.has(mob_id) and typeof(converted_mobs[mob_id]) == TYPE_DICTIONARY:
		return converted_mobs[mob_id] as Dictionary
	return {}


func acquire_quantum_key() -> void:
	if has_quantum_key:
		return
	has_quantum_key = true
	quantum_key_acquired.emit()


func mark_truth_discovered() -> void:
	if truth_discovered:
		return
	truth_discovered = true
	truth_discovered_changed.emit(true)


func collect_false_memory(memory_id: StringName) -> void:
	if collected_memories.has(memory_id):
		return
	collected_memories.append(memory_id)
	false_memory_collected.emit(memory_id, collected_memories.size())


func is_false_memory_collected(memory_id: StringName) -> bool:
	return collected_memories.has(memory_id)


func collect_document(doc_id: StringName, title: String, doi: String = "") -> void:
	if collected_documents.has(doc_id):
		return
	collected_documents[doc_id] = {
		"title": title,
		"doi": doi,
	}
	document_collected.emit(doc_id, title, doi, collected_documents.size())


func is_document_collected(doc_id: StringName) -> bool:
	return collected_documents.has(doc_id)


func get_collected_document_count() -> int:
	return collected_documents.size()


func set_mechanism_state(
	mechanism_id: StringName,
	is_active: bool,
	emit_change: bool = true
) -> void:
	if mechanism_id == &"":
		return
	var previous: Variant = mechanism_states.get(mechanism_id, null)
	if previous != null and bool(previous) == is_active:
		return
	mechanism_states[mechanism_id] = is_active
	if emit_change:
		mechanism_state_changed.emit(mechanism_id, is_active)


func is_mechanism_active(mechanism_id: StringName) -> bool:
	return bool(mechanism_states.get(mechanism_id, false))


func are_mechanisms_satisfied(
	mechanism_ids: Array[StringName],
	require_all: bool = true
) -> bool:
	if mechanism_ids.is_empty():
		return true
	if require_all:
		for mech_id: StringName in mechanism_ids:
			if not is_mechanism_active(mech_id):
				return false
		return true
	for mech_id: StringName in mechanism_ids:
		if is_mechanism_active(mech_id):
			return true
	return false


func mark_door_opened(door_id: StringName) -> void:
	if door_id == &"":
		return
	opened_doors[door_id] = true


func unmark_door_opened(door_id: StringName) -> void:
	if door_id == &"":
		return
	opened_doors.erase(door_id)


func is_door_opened(door_id: StringName) -> bool:
	return bool(opened_doors.get(door_id, false))


func notify_door_state(door_id: StringName, state: StringName) -> void:
	door_state_changed.emit(door_id, state)


func set_terminal_state(terminal_id: StringName, state: StringName) -> void:
	if terminal_id == &"":
		return
	terminal_states[terminal_id] = state


func get_terminal_state(
	terminal_id: StringName,
	fallback: StringName = &"active"
) -> StringName:
	if terminal_states.has(terminal_id):
		return StringName(terminal_states[terminal_id])
	return fallback


func notify_rsa_terminal_interacted(terminal_id: StringName, state: StringName) -> void:
	rsa_terminal_interacted.emit(terminal_id, state, has_quantum_key)


func set_capsule_state(capsule_id: StringName, state: StringName) -> void:
	if capsule_id == &"":
		return
	capsule_states[capsule_id] = state


func get_capsule_state(
	capsule_id: StringName,
	fallback: StringName = &"open"
) -> StringName:
	if capsule_states.has(capsule_id):
		return StringName(capsule_states[capsule_id])
	return fallback


func notify_capsule_interacted(capsule_id: StringName, state: StringName) -> void:
	capsule_interacted.emit(capsule_id, state)


func mark_warning_sign_triggered(sign_id: StringName) -> void:
	if sign_id == &"":
		return
	triggered_signs[sign_id] = true


func is_warning_sign_triggered(sign_id: StringName) -> bool:
	return bool(triggered_signs.get(sign_id, false))


func notify_warning_sign(sign_id: StringName, text: String, via_interact: bool) -> void:
	warning_sign_triggered.emit(sign_id, text, via_interact)


func trigger_ending(ending: EndingType) -> void:
	if active_ending != EndingType.NONE or ending == EndingType.NONE:
		return
	active_ending = ending
	ending_triggered.emit(ending)


func reset_state(new_seed: int = -1) -> void:
	if new_seed >= 0:
		world_seed = new_seed
	else:
		world_seed = DEFAULT_WORLD_SEED
	room_seeds.clear()
	current_room_id = &""
	current_sector = SectorId.CAPSULE
	current_room_bounds = Rect2(0.0, 0.0, 1280.0, 720.0)
	mobs_converted = 0
	total_surface_mobs = 0
	has_quantum_key = false
	truth_discovered = false
	collected_memories.clear()
	collected_documents.clear()
	opened_doors.clear()
	mechanism_states.clear()
	terminal_states.clear()
	capsule_states.clear()
	triggered_signs.clear()
	converted_mobs.clear()
	active_ending = EndingType.NONE
