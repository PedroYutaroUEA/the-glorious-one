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
signal ending_triggered(ending: EndingType)
signal interaction_prompt_changed(is_visible: bool, prompt_text: String)

const DEFAULT_WORLD_SEED: int = 420501

var world_seed: int = DEFAULT_WORLD_SEED
var current_room_id: StringName = &""
var current_sector: SectorId = SectorId.CAPSULE
var current_room_bounds: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)

var mobs_converted: int = 0
var total_surface_mobs: int = 0
var has_quantum_key: bool = false
var truth_discovered: bool = false
var collected_memories: Array[StringName] = []
var active_ending: EndingType = EndingType.NONE


func get_room_seed(room_id: StringName) -> int:
	# FNV-1a 32-bit deterministic hash combining world_seed and room_id.
	var hash_val: int = 2166136261 ^ (world_seed & 0xFFFFFFFF)
	var bytes: PackedByteArray = String(room_id).to_utf8_buffer()
	for byte_val: int in bytes:
		hash_val = ((hash_val ^ byte_val) * 16777619) & 0xFFFFFFFF
	return hash_val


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
	current_room_id = &""
	current_sector = SectorId.CAPSULE
	current_room_bounds = Rect2(0.0, 0.0, 1280.0, 720.0)
	mobs_converted = 0
	total_surface_mobs = 0
	has_quantum_key = false
	truth_discovered = false
	collected_memories.clear()
	active_ending = EndingType.NONE
