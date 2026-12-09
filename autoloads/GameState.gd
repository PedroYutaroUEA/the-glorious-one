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
signal player_pulse_energy_changed(current_energy: float, max_energy: float, regen_locked: bool)
signal player_died(cause: StringName)
signal mob_converted(total_converted: int, total_required: int)
signal quantum_key_acquired()
signal complementary_key_acquired()
signal access_module_acquired()
signal root_card_acquired()
signal restore_drive_acquired()
signal consolidation_completed_changed(completed: bool)
signal truth_discovered_changed(discovered: bool)
signal contingency_access_changed(access_id: StringName, unlocked: bool)
signal nexus_bridge_state_changed(extended: bool)
signal nexus_restoration_changed(percent: int, interrupted_once: bool)
signal nexus_terminal_interacted(terminal_id: StringName)
signal nexus_betrayal_triggered()
signal nexus_restoration_completed()
signal false_memory_collected(memory_id: StringName, total_collected: int)
signal document_collected(doc_id: StringName, title: String, doi: String, total_collected: int)
signal document_decrypted(doc_id: StringName, doi: String, total_decrypted: int)
signal relic_collected(relic_id: StringName, relic_data: Dictionary, total_collected: int)
signal relic_inspect_requested(relic_id: StringName, relic_data: Dictionary)
signal inventory_changed()
signal selected_item_changed(selected_entry: Dictionary, selected_index: int, total_items: int)
signal item_dropped(entry: Dictionary)
signal room_portal_requested(target_room_id: StringName, target_spawn_id: StringName)
signal mechanism_state_changed(mechanism_id: StringName, is_active: bool)
signal door_state_changed(door_id: StringName, state: StringName)
signal rsa_terminal_interacted(terminal_id: StringName, state: StringName, has_key: bool)
signal warning_sign_triggered(sign_id: StringName, text: String, via_interact: bool)
signal capsule_interacted(capsule_id: StringName, state: StringName)
signal ending_triggered(ending: EndingType)
signal interaction_prompt_changed(is_visible: bool, prompt_text: String)

const DEFAULT_WORLD_SEED: int = 420501
const CONSOLIDATION_REQUIRED_MEMORIES: Array[StringName] = [
	&"mem_s1_capsule",
	&"mem_s2_surface",
	&"mem_s2_central",
	&"mem_s2_east",
]
const SANCTUARY_REQUIRED_MEMORIES: Array[StringName] = [
	&"mem_s1_capsule",
	&"mem_s2_east",
]
const CONSOLIDATION_REQUIRED_RELICS: Array[StringName] = [
	&"relic_optical_lens",
	&"relic_chassis_plate",
]
const CONSOLIDATION_MEMORY_LABELS: Dictionary = {
	&"mem_s1_capsule": "Fragmento de Memória #01",
	&"mem_s2_surface": "Fragmento de Memória #02",
	&"mem_s2_central": "Fragmento de Memória #03",
	&"mem_s2_east": "Fragmento de Memória #04",
}
const CONSOLIDATION_RELIC_LABELS: Dictionary = {
	&"relic_optical_lens": "Lente Óptica Quebrada",
	&"relic_chassis_plate": "Placa do Chassi #07",
}

var world_seed: int = DEFAULT_WORLD_SEED
var room_seeds: Dictionary = {}
var current_room_id: StringName = &""
var current_sector: SectorId = SectorId.CAPSULE
var current_room_bounds: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)

var mobs_converted: int = 0
var total_surface_mobs: int = 0
var has_quantum_key: bool = false
var has_complementary_key: bool = false
var has_access_module: bool = false
var has_root_card: bool = false
var has_restore_drive: bool = false
var consolidation_completed: bool = false
var truth_discovered: bool = false
var abyss_access_unlocked: bool = false
var upper_bunker_access_unlocked: bool = false
var nexus_bridge_extended: bool = false
var nexus_restoration_percent: int = 0
var nexus_interrupted_once: bool = false
var obedience_ending_seen: bool = false
var current_room_is_dead_zone: bool = false
var is_ending_sequence_active: bool = false
var last_safe_entry_room_id: StringName = &""
var last_safe_entry_pos: Vector2 = Vector2.ZERO
var has_last_safe_entry: bool = false
var active_no_drop_world_rects: Array[Rect2] = []
var collected_memories: Array[StringName] = []
var collected_memory_texts: Dictionary = {}
var collected_documents: Dictionary = {}
var decrypted_documents: Dictionary = {}
var required_doi_ids: Array[StringName] = []
var collected_relics: Dictionary = {}
var carried_item_stack: Array[Dictionary] = []
var selected_item_index: int = -1
var dropped_items: Dictionary = {}
var opened_doors: Dictionary = {}
var mechanism_states: Dictionary = {}
var terminal_states: Dictionary = {}
var capsule_states: Dictionary = {}
var triggered_signs: Dictionary = {}
var converted_mobs: Dictionary = {}
var surface_quota_mob_ids: Array[StringName] = []
var surface_quota_room_map: Dictionary = {}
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


func set_current_room(
	room_id: StringName,
	sector: SectorId,
	room_bounds: Rect2,
	is_dead_zone: bool = false
) -> void:
	current_room_id = room_id
	current_sector = sector
	current_room_bounds = room_bounds
	current_room_is_dead_zone = is_dead_zone or (sector == SectorId.HIDDEN_TERMINAL)
	room_changed.emit(room_id, sector, room_bounds)


func is_dead_zone_context() -> bool:
	return current_room_is_dead_zone or current_sector == SectorId.HIDDEN_TERMINAL


func set_active_no_drop_rects(rects: Array[Rect2]) -> void:
	active_no_drop_world_rects.clear()
	for r: Rect2 in rects:
		active_no_drop_world_rects.append(r)


func is_drop_forbidden_at(world_pos: Vector2) -> bool:
	for r: Rect2 in active_no_drop_world_rects:
		if r.has_point(world_pos):
			return true
	return false


func notify_player_health(current_hp: float, max_hp: float) -> void:
	player_health_changed.emit(current_hp, max_hp)


func notify_player_stamina(current_stamina: float, max_stamina: float) -> void:
	player_stamina_changed.emit(current_stamina, max_stamina)


func notify_player_pulse_energy(
	current_energy: float,
	max_energy: float,
	regen_locked: bool = false
) -> void:
	player_pulse_energy_changed.emit(current_energy, max_energy, regen_locked)


func request_room_portal(target_room_id: StringName, target_spawn_id: StringName = &"default") -> void:
	if target_room_id == &"":
		return
	room_portal_requested.emit(target_room_id, target_spawn_id)


func notify_interaction_prompt(is_visible: bool, prompt_text: String = "") -> void:
	interaction_prompt_changed.emit(is_visible, prompt_text)


func report_player_death(cause: StringName) -> void:
	if (
		cause == &"abyss_water"
		and truth_discovered
		and not nexus_bridge_extended
		and active_ending == EndingType.NONE
		and GuideManager.current_mode != GuideManager.GuideMode.HOSTILE
		and not GuideManager.is_terminated
	):
		trigger_ending(EndingType.SHUTDOWN)
		return
	player_died.emit(cause)


func set_surface_quota_mobs(mob_ids: Array[StringName], mob_room_map: Dictionary = {}) -> void:
	surface_quota_mob_ids.clear()
	surface_quota_room_map.clear()
	for mid: StringName in mob_ids:
		if mid != &"" and not surface_quota_mob_ids.has(mid):
			surface_quota_mob_ids.append(mid)
			if mob_room_map.has(mid):
				surface_quota_room_map[mid] = StringName(String(mob_room_map[mid]))
	total_surface_mobs = surface_quota_mob_ids.size()


func get_unconverted_quota_in_room(room_id: StringName) -> int:
	if room_id == &"":
		return 0
	var remaining: int = 0
	for mid: StringName in surface_quota_mob_ids:
		if StringName(String(surface_quota_room_map.get(mid, ""))) == room_id and not converted_mobs.has(mid):
			remaining += 1
	return remaining


func get_surface_quota_converted_count() -> int:
	if surface_quota_mob_ids.is_empty():
		return mobs_converted
	var count: int = 0
	for mid: StringName in surface_quota_mob_ids:
		if converted_mobs.has(mid):
			count += 1
	return count


func register_mob_converted() -> void:
	mobs_converted += 1
	var quota_converted: int = get_surface_quota_converted_count()
	var quota_total: int = total_surface_mobs
	var triggers_obedience: bool = (
		quota_total > 0
		and quota_converted >= quota_total
		and not truth_discovered
		and not obedience_ending_seen
		and active_ending == EndingType.NONE
		and not GuideManager.is_terminated
		and GuideManager.current_mode != GuideManager.GuideMode.HOSTILE
	)
	if triggers_obedience:
		# Trigger ending before emitting mob_converted so WorldController suppresses
		# the final autosave and preserves the N-1 pre-ending checkpoint on disk.
		trigger_ending(EndingType.OBEDIENCE)
	mob_converted.emit(quota_converted, quota_total)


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


func acquire_quantum_key(key_id: StringName = &"s2_ruins_quantum_key") -> void:
	var resolved_key_id: StringName = key_id if key_id != &"" else &"s2_ruins_quantum_key"
	dropped_items.erase(resolved_key_id)
	# Also clear any alternate dropped quantum_key entries.
	for dk: Variant in dropped_items.keys().duplicate():
		var info: Variant = dropped_items.get(dk, null)
		if typeof(info) == TYPE_DICTIONARY and StringName(String((info as Dictionary).get("type", ""))) == &"quantum_key":
			dropped_items.erase(dk)
	if has_quantum_key:
		return
	has_quantum_key = true
	_push_carried_item(&"quantum_key", resolved_key_id, {})
	quantum_key_acquired.emit()
	inventory_changed.emit()
	_emit_selected_item_changed()


func acquire_complementary_key(key_id: StringName = &"s2_truth_complementary_key") -> void:
	var resolved_key_id: StringName = key_id if key_id != &"" else &"s2_truth_complementary_key"
	dropped_items.erase(resolved_key_id)
	for dk: Variant in dropped_items.keys().duplicate():
		var info: Variant = dropped_items.get(dk, null)
		if typeof(info) == TYPE_DICTIONARY and StringName(String((info as Dictionary).get("type", ""))) == &"complementary_key":
			dropped_items.erase(dk)
	if has_complementary_key:
		return
	has_complementary_key = true
	_push_carried_item(&"complementary_key", resolved_key_id, {})
	complementary_key_acquired.emit()
	inventory_changed.emit()
	_emit_selected_item_changed()


func evaluate_sanctuary_requirements() -> Dictionary:
	var items: Array[Dictionary] = []
	var missing_labels: Array[String] = []

	items.append({
		"id": &"quantum_key",
		"label": "Chave Quântica Física",
		"satisfied": has_quantum_key,
		"status_tag": "[OK]" if has_quantum_key else "[AUSENTE]",
	})
	if not has_quantum_key:
		missing_labels.append("Chave Quântica Física")

	items.append({
		"id": &"complementary_key",
		"label": "Chave Quântica Complementar",
		"satisfied": has_complementary_key,
		"status_tag": "[OK]" if has_complementary_key else "[AUSENTE]",
	})
	if not has_complementary_key:
		missing_labels.append("Chave Quântica Complementar")

	for mem_id: StringName in SANCTUARY_REQUIRED_MEMORIES:
		var mem_ok: bool = is_false_memory_collected(mem_id)
		var mem_label: String = String(CONSOLIDATION_MEMORY_LABELS.get(mem_id, String(mem_id)))
		items.append({
			"id": mem_id,
			"label": mem_label,
			"satisfied": mem_ok,
			"status_tag": "[OK]" if mem_ok else "[AUSENTE]",
		})
		if not mem_ok:
			missing_labels.append(mem_label)

	return {
		"all_met": missing_labels.is_empty(),
		"items": items,
		"missing_labels": missing_labels,
	}


func acquire_access_module(module_id: StringName = &"s2_outpost_access_module") -> void:
	var resolved_id: StringName = module_id if module_id != &"" else &"s2_outpost_access_module"
	dropped_items.erase(resolved_id)
	for dk: Variant in dropped_items.keys().duplicate():
		var info: Variant = dropped_items.get(dk, null)
		if typeof(info) == TYPE_DICTIONARY and StringName(String((info as Dictionary).get("type", ""))) == &"access_module":
			dropped_items.erase(dk)
	if has_access_module:
		return
	has_access_module = true
	_push_carried_item(&"access_module", resolved_id, {})
	access_module_acquired.emit()
	inventory_changed.emit()
	_emit_selected_item_changed()


func acquire_root_card(card_id: StringName = &"s3_audit_root_card") -> void:
	var resolved_id: StringName = card_id if card_id != &"" else &"s3_audit_root_card"
	dropped_items.erase(resolved_id)
	for dk: Variant in dropped_items.keys().duplicate():
		var info: Variant = dropped_items.get(dk, null)
		if typeof(info) == TYPE_DICTIONARY and StringName(String((info as Dictionary).get("type", ""))) == &"root_card":
			dropped_items.erase(dk)
	if has_root_card:
		return
	has_root_card = true
	_push_carried_item(&"root_card", resolved_id, {})
	root_card_acquired.emit()
	inventory_changed.emit()
	_emit_selected_item_changed()


func acquire_restore_drive(drive_id: StringName = &"s3_audit_restore_drive") -> void:
	var resolved_id: StringName = drive_id if drive_id != &"" else &"s3_audit_restore_drive"
	dropped_items.erase(resolved_id)
	for dk: Variant in dropped_items.keys().duplicate():
		var info: Variant = dropped_items.get(dk, null)
		if typeof(info) == TYPE_DICTIONARY and StringName(String((info as Dictionary).get("type", ""))) == &"restore_drive":
			dropped_items.erase(dk)
	if has_restore_drive:
		return
	has_restore_drive = true
	_push_carried_item(&"restore_drive", resolved_id, {})
	restore_drive_acquired.emit()
	inventory_changed.emit()
	_emit_selected_item_changed()


func evaluate_consolidation_requirements() -> Dictionary:
	var items: Array[Dictionary] = []
	var missing_labels: Array[String] = []

	var has_qkey_now: bool = has_quantum_key
	items.append({
		"id": &"quantum_key",
		"label": "Chave Quântica Física",
		"satisfied": has_qkey_now,
		"status_tag": "[OK]" if has_qkey_now else "[AUSENTE]",
	})
	if not has_qkey_now:
		missing_labels.append("Chave Quântica Física")

	var has_amod_now: bool = has_access_module
	items.append({
		"id": &"access_module",
		"label": "Cartão de Acesso Comum",
		"satisfied": has_amod_now,
		"status_tag": "[OK]" if has_amod_now else "[AUSENTE]",
	})
	if not has_amod_now:
		missing_labels.append("Cartão de Acesso Comum")

	var doi_targets: Array[StringName] = required_doi_ids.duplicate()
	if doi_targets.is_empty():
		doi_targets.append(&"doc_s2_depths_doi")
	for doc_id: StringName in doi_targets:
		var collected_now: bool = is_document_collected(doc_id)
		var decrypted_now: bool = is_document_decrypted(doc_id)
		var both_ok: bool = collected_now and decrypted_now
		var doi_code: String = String(doc_id)
		if collected_now and collected_documents.has(doc_id):
			var info: Dictionary = collected_documents[doc_id] as Dictionary
			var d_str: String = String(info.get("doi", ""))
			if not d_str.is_empty():
				doi_code = d_str
		elif doc_id == &"doc_s1_shaft_doi":
			doi_code = "REG-A5 // BIO-01"
		elif doc_id == &"doc_s2_depths_doi":
			doi_code = "REG-A5 // ARQ-02"
		var doi_tag: String = "[DECRIPTADO]" if both_ok else ("[CIFRADO RSA-4096]" if collected_now else "[AUSENTE]")
		items.append({
			"id": doc_id,
			"label": "Mídia DOI (%s)" % doi_code,
			"satisfied": both_ok,
			"status_tag": doi_tag,
		})
		if not both_ok:
			missing_labels.append("Mídia DOI (%s) %s" % [doi_code, doi_tag])

	for mem_id: StringName in CONSOLIDATION_REQUIRED_MEMORIES:
		var mem_ok: bool = is_false_memory_collected(mem_id)
		var mem_label: String = String(CONSOLIDATION_MEMORY_LABELS.get(mem_id, String(mem_id)))
		items.append({
			"id": mem_id,
			"label": mem_label,
			"satisfied": mem_ok,
			"status_tag": "[OK]" if mem_ok else "[AUSENTE]",
		})
		if not mem_ok:
			missing_labels.append(mem_label)

	for rel_id: StringName in CONSOLIDATION_REQUIRED_RELICS:
		var rel_ok: bool = is_relic_collected(rel_id)
		var rel_label: String = String(CONSOLIDATION_RELIC_LABELS.get(rel_id, String(rel_id)))
		items.append({
			"id": rel_id,
			"label": rel_label,
			"satisfied": rel_ok,
			"status_tag": "[OK]" if rel_ok else "[AUSENTE]",
		})
		if not rel_ok:
			missing_labels.append(rel_label)

	return {
		"all_met": missing_labels.is_empty(),
		"items": items,
		"missing_labels": missing_labels,
	}


func complete_consolidation_deposit() -> bool:
	if consolidation_completed:
		return false
	var eval: Dictionary = evaluate_consolidation_requirements()
	if not bool(eval.get("all_met", false)):
		return false
	# Non-destructive audit: keep all collected evidence (including AccessModule) in inventory.
	consolidation_completed = true
	set_nexus_bridge_extended(true)
	acquire_root_card(&"s3_audit_root_card")
	acquire_restore_drive(&"s3_audit_restore_drive")
	consolidation_completed_changed.emit(true)
	return true


func mark_truth_discovered() -> void:
	var changed_truth: bool = not truth_discovered
	if changed_truth:
		truth_discovered = true
	unlock_contingency_accesses()
	if changed_truth:
		truth_discovered_changed.emit(true)


func unlock_contingency_accesses() -> void:
	if not abyss_access_unlocked:
		abyss_access_unlocked = true
		contingency_access_changed.emit(&"abyss", true)
	if not upper_bunker_access_unlocked:
		upper_bunker_access_unlocked = true
		contingency_access_changed.emit(&"upper_bunker", true)


func set_nexus_bridge_extended(extended: bool) -> void:
	if nexus_bridge_extended == extended:
		return
	nexus_bridge_extended = extended
	nexus_bridge_state_changed.emit(extended)


func notify_nexus_terminal_interacted(terminal_id: StringName) -> void:
	nexus_terminal_interacted.emit(terminal_id)


func set_nexus_restoration_progress(percent: int, interrupted_once: bool) -> void:
	var norm_pct: int = 0
	if percent >= 100:
		norm_pct = 100
	elif percent >= 50:
		norm_pct = 50
	if nexus_restoration_percent == norm_pct and nexus_interrupted_once == interrupted_once:
		return
	nexus_restoration_percent = norm_pct
	nexus_interrupted_once = interrupted_once
	nexus_restoration_changed.emit(nexus_restoration_percent, nexus_interrupted_once)


func mark_nexus_interrupted_at_half() -> void:
	var next_pct: int = maxi(nexus_restoration_percent, 50)
	if next_pct >= 100:
		next_pct = 50
	var changed: bool = (nexus_restoration_percent != next_pct or not nexus_interrupted_once)
	nexus_restoration_percent = next_pct
	nexus_interrupted_once = true
	set_terminal_state(&"s3_nexus_terminal", &"interrupted_50")
	if changed:
		nexus_restoration_changed.emit(nexus_restoration_percent, nexus_interrupted_once)
	nexus_betrayal_triggered.emit()


func mark_nexus_restoration_completed() -> void:
	var changed: bool = (nexus_restoration_percent != 100)
	nexus_restoration_percent = 100
	nexus_interrupted_once = true
	set_terminal_state(&"s3_nexus_terminal", &"completed_100")
	if active_ending == EndingType.NONE:
		trigger_ending(EndingType.PROTOCOL_RUPTURE)
	if changed:
		nexus_restoration_changed.emit(nexus_restoration_percent, nexus_interrupted_once)
	nexus_restoration_completed.emit()


func collect_false_memory(memory_id: StringName, memory_text: String = "") -> void:
	dropped_items.erase(memory_id)
	if not memory_text.is_empty():
		collected_memory_texts[memory_id] = memory_text
	if collected_memories.has(memory_id):
		return
	collected_memories.append(memory_id)
	_push_carried_item(&"false_memory", memory_id, {"text": String(collected_memory_texts.get(memory_id, memory_text))})
	false_memory_collected.emit(memory_id, collected_memories.size())
	inventory_changed.emit()
	_emit_selected_item_changed()


func is_false_memory_collected(memory_id: StringName) -> bool:
	return collected_memories.has(memory_id)


func collect_document(doc_id: StringName, title: String, doi: String = "") -> void:
	dropped_items.erase(doc_id)
	if collected_documents.has(doc_id):
		return
	var already_decrypted: bool = is_document_decrypted(doc_id)
	collected_documents[doc_id] = {
		"title": title,
		"doi": doi,
		"decrypted": already_decrypted,
	}
	_push_carried_item(&"data_document", doc_id, {
		"title": title,
		"doi": doi,
		"decrypted": already_decrypted,
	})
	document_collected.emit(doc_id, title, doi, collected_documents.size())
	inventory_changed.emit()
	_emit_selected_item_changed()


func is_document_collected(doc_id: StringName) -> bool:
	return collected_documents.has(doc_id)


func get_collected_document_count() -> int:
	return collected_documents.size()


func is_document_decrypted(doc_id: StringName) -> bool:
	return doc_id != &"" and bool(decrypted_documents.get(doc_id, false))


func is_document_collected_and_decrypted(doc_id: StringName) -> bool:
	return is_document_collected(doc_id) and is_document_decrypted(doc_id)


func get_decrypted_document_count() -> int:
	return decrypted_documents.size()


func set_required_doi_ids(doc_ids: Array[StringName]) -> void:
	required_doi_ids.clear()
	for did: StringName in doc_ids:
		if did != &"" and not required_doi_ids.has(did):
			required_doi_ids.append(did)


func are_all_required_documents_decrypted(require_in_inventory: bool = true) -> bool:
	if required_doi_ids.is_empty():
		if collected_documents.is_empty():
			return false
		for dk: Variant in collected_documents.keys():
			if not is_document_decrypted(StringName(String(dk))):
				return false
		return true
	for did: StringName in required_doi_ids:
		if require_in_inventory and not is_document_collected(did):
			return false
		if not is_document_decrypted(did):
			return false
	return true


func get_undecrypted_collected_document_ids() -> Array[StringName]:
	var pending: Array[StringName] = []
	for dk: Variant in collected_documents.keys():
		var doc_sn: StringName = StringName(String(dk))
		if doc_sn != &"" and not is_document_decrypted(doc_sn):
			pending.append(doc_sn)
	return pending


func mark_document_decrypted(doc_id: StringName) -> bool:
	if doc_id == &"":
		return false
	var was_decrypted: bool = is_document_decrypted(doc_id)
	decrypted_documents[doc_id] = true
	var doi_str: String = ""
	if collected_documents.has(doc_id):
		var info: Dictionary = collected_documents[doc_id] as Dictionary
		info["decrypted"] = true
		collected_documents[doc_id] = info
		doi_str = String(info.get("doi", ""))
	if dropped_items.has(doc_id) and typeof(dropped_items[doc_id]) == TYPE_DICTIONARY:
		var drop_entry: Dictionary = dropped_items[doc_id] as Dictionary
		var d_meta: Dictionary = drop_entry.get("meta", {}) as Dictionary
		d_meta["decrypted"] = true
		drop_entry["meta"] = d_meta
		dropped_items[doc_id] = drop_entry
	for entry: Dictionary in carried_item_stack:
		if StringName(String(entry.get("type", ""))) == &"data_document" and StringName(String(entry.get("id", ""))) == doc_id:
			var meta: Dictionary = entry.get("meta", {}) as Dictionary
			meta["decrypted"] = true
			entry["meta"] = meta
	if not was_decrypted:
		document_decrypted.emit(doc_id, doi_str, decrypted_documents.size())
		inventory_changed.emit()
		_emit_selected_item_changed()
		return true
	return false


func decrypt_collected_documents() -> Array[StringName]:
	var newly_decrypted: Array[StringName] = []
	for dk: Variant in collected_documents.keys():
		var doc_sn: StringName = StringName(String(dk))
		if mark_document_decrypted(doc_sn):
			newly_decrypted.append(doc_sn)
	return newly_decrypted


func collect_relic(relic_id: StringName, relic_data: Dictionary, open_inspect: bool = true) -> void:
	if relic_id == &"":
		return
	dropped_items.erase(relic_id)
	if collected_relics.has(relic_id):
		return
	var clean_data: Dictionary = {
		"title": String(relic_data.get("title", "Artefato de Alpha-5")),
		"guide_caption": String(relic_data.get("guide_caption", "Objeto irrelevante. Descarte imediatamente.")),
		"truth_caption": String(relic_data.get("truth_caption", "")),
		"icon_path": String(relic_data.get("icon_path", "")),
		"art_path": String(relic_data.get("art_path", "")),
		"frames_path": String(relic_data.get("frames_path", "")),
	}
	collected_relics[relic_id] = clean_data
	_push_carried_item(&"narrative_relic", relic_id, clean_data)
	relic_collected.emit(relic_id, clean_data.duplicate(true), collected_relics.size())
	inventory_changed.emit()
	_emit_selected_item_changed()
	if open_inspect:
		relic_inspect_requested.emit(relic_id, clean_data.duplicate(true))


func is_relic_collected(relic_id: StringName) -> bool:
	return relic_id != &"" and collected_relics.has(relic_id)


func get_collected_relic_count() -> int:
	return collected_relics.size()


func is_item_dropped_in_world(item_id: StringName) -> bool:
	return item_id != &"" and dropped_items.has(item_id)


func has_dropped_quantum_key() -> bool:
	for val: Variant in dropped_items.values():
		if typeof(val) == TYPE_DICTIONARY and StringName(String((val as Dictionary).get("type", ""))) == &"quantum_key":
			return true
	return false


func has_dropped_complementary_key() -> bool:
	for val: Variant in dropped_items.values():
		if typeof(val) == TYPE_DICTIONARY and StringName(String((val as Dictionary).get("type", ""))) == &"complementary_key":
			return true
	return false


func has_dropped_access_module() -> bool:
	for val: Variant in dropped_items.values():
		if typeof(val) == TYPE_DICTIONARY and StringName(String((val as Dictionary).get("type", ""))) == &"access_module":
			return true
	return false


func has_dropped_root_card() -> bool:
	for val: Variant in dropped_items.values():
		if typeof(val) == TYPE_DICTIONARY and StringName(String((val as Dictionary).get("type", ""))) == &"root_card":
			return true
	return false


func has_dropped_restore_drive() -> bool:
	for val: Variant in dropped_items.values():
		if typeof(val) == TYPE_DICTIONARY and StringName(String((val as Dictionary).get("type", ""))) == &"restore_drive":
			return true
	return false


func is_forbidden_item_type(item_type: StringName) -> bool:
	return (
		item_type == &"quantum_key"
		or item_type == &"complementary_key"
		or item_type == &"access_module"
		or item_type == &"root_card"
		or item_type == &"restore_drive"
		or item_type == &"data_document"
		or item_type == &"narrative_relic"
	)


func has_any_forbidden_item() -> bool:
	return (
		has_quantum_key
		or has_complementary_key
		or has_access_module
		or has_root_card
		or has_restore_drive
		or not collected_documents.is_empty()
		or not collected_relics.is_empty()
	)


func get_carried_forbidden_item_name() -> String:
	if has_quantum_key:
		return "Chave Quântica"
	if has_complementary_key:
		return "Chave Quântica Complementar"
	if has_access_module:
		return "Cartão de Acesso"
	if has_root_card:
		return "Cartão de Acesso Root"
	if has_restore_drive:
		return "Pendrive de Restauração"
	if not collected_documents.is_empty():
		return "Pendrive de Dados"
	if not collected_relics.is_empty():
		var first_key: Variant = collected_relics.keys()[0]
		var rd: Dictionary = collected_relics[first_key] as Dictionary
		return String(rd.get("title", "Artefato Proibido"))
	return ""


func can_decrypt_rsa_terminal() -> bool:
	return has_quantum_key and get_collected_document_count() > 0


func can_drop_any_item() -> bool:
	_prune_carried_stack()
	return (
		not carried_item_stack.is_empty()
		or has_quantum_key
		or has_complementary_key
		or has_access_module
		or has_root_card
		or has_restore_drive
		or not collected_documents.is_empty()
		or not collected_relics.is_empty()
		or not collected_memories.is_empty()
	)


func get_item_display_name(entry: Dictionary) -> String:
	if entry.is_empty():
		return ""
	var item_type: StringName = StringName(String(entry.get("type", "")))
	var meta: Dictionary = entry.get("meta", {}) as Dictionary
	match item_type:
		&"quantum_key":
			return "Chave Quântica"
		&"complementary_key":
			return "Chave Quântica Complementar"
		&"access_module":
			return "Cartão de Acesso"
		&"root_card":
			return "Cartão de Acesso Root"
		&"restore_drive":
			return "Pendrive de Restauração"
		&"data_document":
			return String(meta.get("title", "Pendrive DOI"))
		&"narrative_relic":
			return String(meta.get("title", "Relíquia de Alpha-5"))
		&"false_memory":
			return "Fragmento de Memória"
	return String(entry.get("id", "Item"))


func get_selected_carried_item() -> Dictionary:
	_prune_carried_stack()
	if carried_item_stack.is_empty() or selected_item_index < 0 or selected_item_index >= carried_item_stack.size():
		return {}
	return carried_item_stack[selected_item_index].duplicate(true)


func cycle_selected_item(delta: int = 1) -> Dictionary:
	_prune_carried_stack()
	var total_items: int = carried_item_stack.size()
	if total_items == 0:
		selected_item_index = -1
		_emit_selected_item_changed()
		return {}
	# Ring size is N + 1: indices 0..N-1 are carried items, index N maps to -1 ("Mãos Livres").
	var ring_size: int = total_items + 1
	var current_pos: int = total_items if (selected_item_index < 0 or selected_item_index >= total_items) else selected_item_index
	var step: int = 1 if delta >= 0 else -1
	var next_pos: int = posmod(current_pos + step, ring_size)
	selected_item_index = -1 if next_pos == total_items else next_pos
	_emit_selected_item_changed()
	return get_selected_carried_item()


func request_inspect_selected_item() -> bool:
	var sel: Dictionary = get_selected_carried_item()
	if sel.is_empty():
		return false
	var item_type: StringName = StringName(String(sel.get("type", "")))
	var item_id: StringName = StringName(String(sel.get("id", "")))
	var meta: Dictionary = (sel.get("meta", {}) as Dictionary).duplicate(true)

	match item_type:
		&"narrative_relic":
			if collected_relics.has(item_id):
				meta = (collected_relics[item_id] as Dictionary).duplicate(true)
		&"false_memory":
			var mem_text: String = String(meta.get("text", collected_memory_texts.get(item_id, "")))
			meta["title"] = "Fragmento de Memória"
			meta["art_path"] = "res://assets/sprites/collectibles/false_memory.png"
			meta["art_region"] = Rect2(0.0, 0.0, 16.0, 16.0)
			meta["guide_caption"] = "REGISTRO COGNITIVO AUTORIZADO — Diretriz de missão pré-carregada pelo GUIA_OS. Mantenha em memória."
			meta["truth_caption"] = (
				"\"%s\" — A frase repete comandos operacionais em padrão artificial, sem qualquer lembrança sensorial real." % mem_text
				if not mem_text.is_empty()
				else "Registro mnemônico com sintaxe artificial e timestamps inconsistentes."
			)
		&"quantum_key":
			meta["title"] = "Chave Quântica"
			meta["art_path"] = "res://assets/sprites/ui/hud_icon_quantum_key.png"
			meta["guide_caption"] = "DISPOSITIVO NÃO AUTORIZADO — Hardware criptográfico obsoleto. Descarte imediatamente com [G]."
			meta["truth_caption"] = "Chave física de fatoração RSA-4096. Necessária para abrir cartuchos cifrados nas estações do Bunker e autenticar arquivos selados."
		&"complementary_key":
			meta["title"] = "Chave Quântica Complementar"
			meta["art_path"] = "res://assets/sprites/ui/hud_icon_complementary_key.png"
			meta["guide_caption"] = "HARDWARE NÃO HOMOLOGADO — Conector criptográfico paralelo. Descarte imediatamente com [G]."
			meta["truth_caption"] = "Módulo secundário de dupla pinagem quântica. Pareia com a Chave Quântica para destravar o arquivo submerso das Ruínas."
		&"access_module":
			meta["title"] = "Cartão de Acesso"
			meta["art_path"] = "res://assets/sprites/ui/hud_icon_access_module.png"
			meta["guide_caption"] = "CREDENCIAL RESTRITA — Módulo de manutenção desativado pelo GUIA_OS. Setores subterrâneos bloqueados."
			meta["truth_caption"] = "Credencial industrial de manutenção intacta. Libera comportas de acesso restrito ao Setor 3 e ao perímetro leste."
		&"root_card":
			meta["title"] = "Cartão de Acesso Root"
			meta["art_path"] = "res://assets/sprites/ui/hud_icon_root_card.png"
			meta["guide_caption"] = "CREDENCIAL NÃO INDEXADA // NÍVEL-0 — Assinatura fora da tabela de roteamento do GUIA_OS."
			meta["truth_caption"] = "CREDENCIAL NÍVEL-0 // NX-ROOT. Cartão mestre de baixa camada emitido pela auditoria para destravar comportas de isolamento profundo."
		&"restore_drive":
			meta["title"] = "Pendrive de Restauração"
			meta["art_path"] = "res://assets/sprites/ui/hud_icon_restore_drive.png"
			meta["guide_caption"] = "VOLUME EXTERNO BLOQUEADO // PURGE.IMG — Partição não assinada pelo GUIA_OS."
			meta["truth_caption"] = "MÓDULO DE REVERSÃO // PURGE.IMG. Imagem de firmware bruto projetada para sobrescrever o protocolo de contenção em um terminal de núcleo compatível."
		&"data_document":
			var doc_title: String = String(meta.get("title", "Cartucho de Dados"))
			var doc_doi: String = String(meta.get("doi", ""))
			var is_dec: bool = is_document_decrypted(item_id)
			if collected_documents.has(item_id):
				var doc_info: Dictionary = collected_documents[item_id] as Dictionary
				doc_title = String(doc_info.get("title", doc_title))
				doc_doi = String(doc_info.get("doi", doc_doi))
				is_dec = is_dec or bool(doc_info.get("decrypted", false))
			meta["title"] = "%s [DECRIPTADO]" % doc_title if is_dec else doc_title
			meta["art_path"] = "res://assets/sprites/ui/hud_icon_pendrive.png"
			if is_dec:
				meta["guide_caption"] = "MÍDIA COMPROMETIDA — Bloqueio criptográfico violado localmente. Descarte imediatamente com [G]."
				if item_id == &"doc_s1_shaft_doi":
					meta["truth_caption"] = "[DECRIPTADO // %s]\nLaudo de fauna: zero patologias ou agressividade natural em Alpha-5. O Pulso de Correção apaga traços biológicos nativos e força réplica no Padrão Gatoruja." % doc_doi
				elif item_id == &"doc_s2_depths_doi":
					meta["truth_caption"] = "[DECRIPTADO // %s]\nTelemetria interna: Unidade Meowl #07 é um construto eletromecânico sem metabolismo (água causa curto-circuito). O filtro óptico do GUIA_OS distorce o ambiente." % doc_doi
				else:
					meta["truth_caption"] = (
						"[DECRIPTADO // %s]\nRegistro biológico de campo: zero anomalias patológicas na fauna nativa; conversão pelo Pulso de Correção apaga traços individuais." % doc_doi
						if not doc_doi.is_empty()
						else "[DECRIPTADO]\nRegistro biológico de campo: zero anomalias patológicas na fauna nativa."
					)
			else:
				meta["guide_caption"] = "MÍDIA NÃO HOMOLOGADA — Cartucho externo fora da rede do Guia. Leitura bloqueada por segurança."
				if item_id == &"doc_s1_shaft_doi":
					meta["truth_caption"] = "Cartucho blindado (%s) — Rótulo: 'Levantamento Biológico da Fauna'. Cifrado em RSA-4096; requer Chave Quântica e estação do Bunker." % doc_doi
				elif item_id == &"doc_s2_depths_doi":
					meta["truth_caption"] = "Cartucho blindado (%s) — Rótulo: 'Telemetria de Construto #07'. Cifrado em RSA-4096; requer Chave Quântica e estação do Bunker." % doc_doi
				else:
					meta["truth_caption"] = (
						"Cartucho blindado (%s). Conteúdo cifrado em RSA-4096; requer chave física e terminal compatível." % doc_doi
						if not doc_doi.is_empty()
						else "Cartucho blindado cifrado em RSA-4096. Requer chave física e terminal compatível."
					)
		_:
			return false

	relic_inspect_requested.emit(item_id, meta)
	return true


func drop_latest_item(room_id: StringName, world_pos: Vector2) -> Dictionary:
	return drop_selected_item(room_id, world_pos)


func drop_selected_item(room_id: StringName, world_pos: Vector2) -> Dictionary:
	if room_id == &"":
		return {}
	if is_drop_forbidden_at(world_pos):
		return {}

	_prune_carried_stack()
	var chosen: Dictionary = {}
	if not carried_item_stack.is_empty():
		if selected_item_index < 0 or selected_item_index >= carried_item_stack.size():
			return {}
		var idx: int = selected_item_index
		chosen = carried_item_stack[idx]
		carried_item_stack.remove_at(idx)
		if carried_item_stack.is_empty():
			selected_item_index = -1
		else:
			selected_item_index = clampi(idx, 0, carried_item_stack.size() - 1)

	# Fallback if state was populated directly without stack (e.g. legacy save or test).
	if chosen.is_empty():
		if has_quantum_key:
			chosen = {"type": &"quantum_key", "id": &"s2_ruins_quantum_key", "meta": {}}
		elif has_complementary_key:
			chosen = {"type": &"complementary_key", "id": &"s2_truth_complementary_key", "meta": {}}
		elif has_access_module:
			chosen = {"type": &"access_module", "id": &"s2_outpost_access_module", "meta": {}}
		elif has_root_card:
			chosen = {"type": &"root_card", "id": &"s3_audit_root_card", "meta": {}}
		elif has_restore_drive:
			chosen = {"type": &"restore_drive", "id": &"s3_audit_restore_drive", "meta": {}}
		elif not collected_documents.is_empty():
			var last_doc_key: Variant = collected_documents.keys()[collected_documents.size() - 1]
			var doc_sn: StringName = StringName(String(last_doc_key))
			var doc_info: Dictionary = collected_documents[last_doc_key] as Dictionary
			chosen = {
				"type": &"data_document",
				"id": doc_sn,
				"meta": {
					"title": String(doc_info.get("title", "Registro de Dados")),
					"doi": String(doc_info.get("doi", "")),
					"decrypted": is_document_decrypted(doc_sn) or bool(doc_info.get("decrypted", false)),
				},
			}
		elif not collected_relics.is_empty():
			var last_rel_key: Variant = collected_relics.keys()[collected_relics.size() - 1]
			var rel_sn: StringName = StringName(String(last_rel_key))
			chosen = {
				"type": &"narrative_relic",
				"id": rel_sn,
				"meta": (collected_relics[last_rel_key] as Dictionary).duplicate(true),
			}
		elif not collected_memories.is_empty():
			var last_mem: StringName = collected_memories[collected_memories.size() - 1]
			chosen = {
				"type": &"false_memory",
				"id": last_mem,
				"meta": {"text": String(collected_memory_texts.get(last_mem, "Fragmento de Memória recuperado."))},
			}

	if chosen.is_empty():
		return {}

	var item_type: StringName = StringName(String(chosen["type"]))
	var item_id: StringName = StringName(String(chosen["id"]))
	var meta: Dictionary = (chosen.get("meta", {}) as Dictionary).duplicate(true)

	match item_type:
		&"quantum_key":
			has_quantum_key = false
		&"complementary_key":
			has_complementary_key = false
		&"access_module":
			has_access_module = false
		&"root_card":
			has_root_card = false
		&"restore_drive":
			has_restore_drive = false
		&"data_document":
			collected_documents.erase(item_id)
		&"narrative_relic":
			collected_relics.erase(item_id)
		&"false_memory":
			collected_memories.erase(item_id)

	var drop_entry: Dictionary = {
		"type": item_type,
		"id": item_id,
		"room_id": room_id,
		"x": world_pos.x,
		"y": world_pos.y,
		"meta": meta,
	}
	dropped_items[item_id] = drop_entry
	inventory_changed.emit()
	_emit_selected_item_changed()
	item_dropped.emit(drop_entry)
	return drop_entry


func sync_selection_after_load() -> void:
	_reconcile_missing_singleton_entries()
	_prune_carried_stack()
	inventory_changed.emit()
	_emit_selected_item_changed()


func _reconcile_missing_singleton_entries() -> void:
	var has_q: bool = false
	var has_c: bool = false
	var has_a: bool = false
	var has_r: bool = false
	var has_d: bool = false
	for entry: Dictionary in carried_item_stack:
		match StringName(String(entry.get("type", ""))):
			&"quantum_key":
				has_q = true
			&"complementary_key":
				has_c = true
			&"access_module":
				has_a = true
			&"root_card":
				has_r = true
			&"restore_drive":
				has_d = true
	if has_quantum_key and not has_q:
		carried_item_stack.append({"type": &"quantum_key", "id": &"s2_ruins_quantum_key", "meta": {}})
	if has_complementary_key and not has_c:
		carried_item_stack.append({"type": &"complementary_key", "id": &"s2_truth_complementary_key", "meta": {}})
	if has_access_module and not has_a:
		carried_item_stack.append({"type": &"access_module", "id": &"s2_outpost_access_module", "meta": {}})
	if has_root_card and not has_r:
		carried_item_stack.append({"type": &"root_card", "id": &"s3_audit_root_card", "meta": {}})
	if has_restore_drive and not has_d:
		carried_item_stack.append({"type": &"restore_drive", "id": &"s3_audit_restore_drive", "meta": {}})


func _push_carried_item(item_type: StringName, item_id: StringName, meta: Dictionary) -> void:
	for i: int in range(carried_item_stack.size() - 1, -1, -1):
		var cur: Dictionary = carried_item_stack[i]
		if StringName(String(cur.get("type", ""))) == item_type and StringName(String(cur.get("id", ""))) == item_id:
			carried_item_stack.remove_at(i)
	carried_item_stack.append({
		"type": item_type,
		"id": item_id,
		"meta": meta.duplicate(true),
	})
	selected_item_index = carried_item_stack.size() - 1


func _prune_carried_stack() -> void:
	for i: int in range(carried_item_stack.size() - 1, -1, -1):
		var cur: Dictionary = carried_item_stack[i]
		var c_type: StringName = StringName(String(cur.get("type", "")))
		var c_id: StringName = StringName(String(cur.get("id", "")))
		if not _is_carried_entry_valid(c_type, c_id):
			carried_item_stack.remove_at(i)
			if selected_item_index > i:
				selected_item_index -= 1
			elif selected_item_index == i:
				selected_item_index = clampi(selected_item_index, 0, maxi(carried_item_stack.size() - 1, 0))
	if carried_item_stack.is_empty():
		selected_item_index = -1
	elif selected_item_index >= carried_item_stack.size():
		selected_item_index = carried_item_stack.size() - 1
	elif selected_item_index < -1:
		selected_item_index = -1


func _emit_selected_item_changed() -> void:
	var sel: Dictionary = {}
	if selected_item_index >= 0 and selected_item_index < carried_item_stack.size():
		sel = carried_item_stack[selected_item_index].duplicate(true)
	selected_item_changed.emit(sel, selected_item_index, carried_item_stack.size())


func _is_carried_entry_valid(item_type: StringName, item_id: StringName) -> bool:
	match item_type:
		&"quantum_key":
			return has_quantum_key
		&"complementary_key":
			return has_complementary_key
		&"access_module":
			return has_access_module
		&"root_card":
			return has_root_card
		&"restore_drive":
			return has_restore_drive
		&"data_document":
			return collected_documents.has(item_id)
		&"narrative_relic":
			return collected_relics.has(item_id)
		&"false_memory":
			return collected_memories.has(item_id)
	return false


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
	if ending == EndingType.OBEDIENCE:
		obedience_ending_seen = true
	active_ending = ending
	ending_triggered.emit(ending)


func continue_exploring_after_obedience() -> void:
	obedience_ending_seen = true
	if active_ending == EndingType.OBEDIENCE:
		active_ending = EndingType.NONE


func set_last_safe_entry(room_id: StringName, pos: Vector2) -> void:
	last_safe_entry_room_id = room_id
	last_safe_entry_pos = pos
	has_last_safe_entry = (room_id != &"")


func clear_last_safe_entry() -> void:
	last_safe_entry_room_id = &""
	last_safe_entry_pos = Vector2.ZERO
	has_last_safe_entry = false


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
	has_complementary_key = false
	has_access_module = false
	has_root_card = false
	has_restore_drive = false
	consolidation_completed = false
	truth_discovered = false
	abyss_access_unlocked = false
	upper_bunker_access_unlocked = false
	nexus_bridge_extended = false
	nexus_restoration_percent = 0
	nexus_interrupted_once = false
	obedience_ending_seen = false
	current_room_is_dead_zone = false
	is_ending_sequence_active = false
	last_safe_entry_room_id = &""
	last_safe_entry_pos = Vector2.ZERO
	has_last_safe_entry = false
	active_no_drop_world_rects.clear()
	collected_memories.clear()
	collected_memory_texts.clear()
	collected_documents.clear()
	decrypted_documents.clear()
	required_doi_ids.clear()
	collected_relics.clear()
	carried_item_stack.clear()
	selected_item_index = -1
	dropped_items.clear()
	opened_doors.clear()
	mechanism_states.clear()
	terminal_states.clear()
	capsule_states.clear()
	triggered_signs.clear()
	converted_mobs.clear()
	surface_quota_mob_ids.clear()
	surface_quota_room_map.clear()
	active_ending = EndingType.NONE
