extends Node

const EXPECTED_ASSETS: Dictionary = {
	"res://assets/sprites/ui/hud_panel.png": Vector2i(24, 24),
	"res://assets/sprites/ui/hud_slot.png": Vector2i(24, 24),
	"res://assets/sprites/ui/hud_battery_icon.png": Vector2i(16, 16),
	"res://assets/sprites/ui/hud_clock_icons.png": Vector2i(48, 16),
	"res://assets/sprites/ui/hud_signal_icons.png": Vector2i(64, 16),
	"res://assets/sprites/ui/hud_icon_quantum_key.png": Vector2i(16, 16),
	"res://assets/sprites/ui/hud_icon_pendrive.png": Vector2i(16, 16),
	"res://assets/sprites/ui/hud_dir_arrow.png": Vector2i(16, 16),
	"res://assets/sprites/ui/box_normal.png": Vector2i(24, 24),
	"res://assets/sprites/ui/box_warning.png": Vector2i(24, 24),
	"res://assets/sprites/ui/box_glitch.png": Vector2i(24, 24),
	"res://assets/sprites/ui/box_boss_intact.png": Vector2i(24, 24),
	"res://assets/sprites/ui/box_boss_damaged_1.png": Vector2i(24, 24),
	"res://assets/sprites/ui/box_boss_damaged_2.png": Vector2i(24, 24),
	"res://assets/sprites/ui/box_boss_damaged_3.png": Vector2i(24, 24),
	"res://assets/sprites/ui/crt_frame.png": Vector2i(24, 24),
	"res://assets/sprites/ui/gatoruja_diagram.png": Vector2i(96, 64),
}

var _failures: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred(&"_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _check_passthrough_controls(node: Node, label: String) -> void:
	var ctrl: Control = node as Control
	if ctrl != null:
		if ctrl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			_failures.append("%s control %s has mouse_filter=%d (expected IGNORE)" % [label, ctrl.name, ctrl.mouse_filter])
		if ctrl.focus_mode != Control.FOCUS_NONE:
			_failures.append("%s control %s has focus_mode=%d (expected NONE)" % [label, ctrl.name, ctrl.focus_mode])
	for child: Node in node.get_children():
		_check_passthrough_controls(child, label)


func _has_canvas_layer_ancestor(node: Node) -> bool:
	var cur: Node = node.get_parent()
	while cur != null:
		if cur is CanvasLayer:
			return true
		cur = cur.get_parent()
	return false


func _run_tests() -> void:
	var tree: SceneTree = get_tree()

	# 1. Validate all 17 PNG-32 assets & .import settings
	for res_path: String in EXPECTED_ASSETS.keys():
		var expected_size: Vector2i = EXPECTED_ASSETS[res_path]
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		_assert(FileAccess.file_exists(abs_path), "Asset exists: %s" % res_path)
		var img: Image = Image.load_from_file(abs_path)
		_assert(img != null and img.get_size() == expected_size, "Dimensions %s == %s" % [res_path, str(expected_size)])
		var imp_path: String = abs_path + ".import"
		_assert(FileAccess.file_exists(imp_path), "Import metadata exists: %s.import" % res_path)
		if FileAccess.file_exists(imp_path):
			var imp_txt: String = FileAccess.get_file_as_string(imp_path)
			_assert(imp_txt.find("compress/mode=0") != -1, "Lossless compress/mode=0 on %s" % res_path)
			_assert(imp_txt.find("mipmaps/generate=false") != -1, "Mipmaps off on %s" % res_path)

	# 2. Load Main scene
	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_scene != null, "Loaded res://scenes/main.tscn")
	var main_node: Node = main_scene.instantiate()
	add_child(main_node)
	await tree.process_frame
	await tree.process_frame

	var player_hud: PlayerHUD = main_node.get_node_or_null(^"PlayerHUD") as PlayerHUD
	var guide_hud: GuideHUD = main_node.get_node_or_null(^"GuideHUD") as GuideHUD
	var guide_director: GuideDirector = main_node.get_node_or_null(^"GuideDirector") as GuideDirector
	var rsa_screen: RSATerminalScreen = main_node.get_node_or_null(^"RSATerminalScreen") as RSATerminalScreen
	var ending_screen: EndingThreeScreen = main_node.get_node_or_null(^"EndingThreeScreen") as EndingThreeScreen
	var hostile_ctrl: HostileEncounterController = main_node.get_node_or_null(^"HostileEncounterController") as HostileEncounterController
	var guide_overlay: GuideOverlay = main_node.get_node_or_null(^"GuideOverlay") as GuideOverlay
	var sector_parallax: SectorParallax = main_node.get_node_or_null(^"SectorParallax") as SectorParallax
	var debug_canvas: CanvasLayer = main_node.get_node_or_null(^"DebugCanvas") as CanvasLayer

	_assert(player_hud != null and guide_hud != null and guide_director != null, "HUD & GuideDirector mounted in Main")
	_assert(rsa_screen != null and ending_screen != null and hostile_ctrl != null, "CRT, Ending3 & HostileController mounted in Main")
	_assert(debug_canvas != null and not debug_canvas.visible, "DebugCanvas hidden by default (F3 toggle)")

	_check_passthrough_controls(player_hud, "PlayerHUD")
	_check_passthrough_controls(guide_hud, "GuideHUD")
	_assert(true, "PlayerHUD and GuideHUD passthrough control audit complete")

	# 3. PlayerHUD updates
	GameState.notify_player_health(25.0, 100.0)
	var pct_label: Label = player_hud.get_node(^"Root/BatteryGroup/BatteryPercent") as Label
	_assert(pct_label.text == "25%", "PlayerHUD battery updates to 25%")

	var owned_lbl: Label = player_hud.get_node(^"Root/KeyItemsGroup/OwnedCountLabel") as Label
	var item_tag: Label = player_hud.get_node(^"Root/KeyItemsGroup/MainItemSlot/ItemTag") as Label
	var queue_lbl: Label = player_hud.get_node(^"Root/KeyItemsGroup/QueuePosLabel") as Label
	_assert(owned_lbl.text == "ITENS: 0" and item_tag.text == "VAZIO", "PlayerHUD starts with 0 items and VAZIO slot")

	GameState.acquire_quantum_key()
	_assert(owned_lbl.text == "ITENS: 1" and item_tag.text == "CHAVE" and queue_lbl.text == "FILA: 1/2", "PlayerHUD MainItemSlot activates Quantum Key (1/2)")

	GameState.collect_document(&"doc_val_01", "Doc Test", "10.48550/arXiv.2026.TEST")
	_assert(owned_lbl.text == "ITENS: 2" and item_tag.text == "DOC" and queue_lbl.text == "FILA: 2/3", "PlayerHUD MainItemSlot activates Pendrive (2/3)")

	GameState.cycle_selected_item(1)
	_assert(GameState.selected_item_index == -1 and item_tag.text == "LIVRE" and queue_lbl.text.find("MÃOS LIVRES") != -1, "PlayerHUD circular N+1 reaches Mãos Livres (-1)")

	# 4. GuideHUD & GuideDirector behaviors (normal, warning, evasion, night glitch)
	GuideManager.push_message("Teste normal", GuideManager.MessageType.DIALOG, 3.0)
	_assert(guide_hud.get_active_box_texture().resource_path.ends_with("box_normal.png"), "GuideHUD uses box_normal for DIALOG")

	GuideManager.push_warning("Desobediência!", 3.0)
	_assert(guide_hud.get_active_box_texture().resource_path.ends_with("box_warning.png"), "GuideHUD uses box_warning for WARNING")

	var asked: bool = guide_director.ask_next_hard_question()
	_assert(asked and guide_hud.get_displayed_question_text().find("Por que não sinto fome?") != -1, "GuideDirector triggers 'Por que não sinto fome?' evasion")

	TimeManager.set_phase(TimeManager.Phase.NIGHT)
	await tree.process_frame
	_assert(GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE, "Night activates GuideMode.INTERFERENCE")
	_assert(guide_hud.get_active_box_texture().resource_path.ends_with("box_glitch.png"), "Night interference displays box_glitch")
	TimeManager.set_phase(TimeManager.Phase.DAY)
	await tree.process_frame

	# 5. RSATerminalScreen locked vs decrypted & focus/pause cleanup (without HOSTILE shortcut)
	rsa_screen.open_for_state(&"active", false)
	_assert(rsa_screen.is_showing_locked() and tree.paused, "RSATerminalScreen opens locked when has_key=false and pauses tree")
	rsa_screen.close_terminal()
	_assert(not rsa_screen.is_terminal_open() and not tree.paused and get_viewport().gui_get_focus_owner() == null, "Closing locked CRT restores unpaused state and null focus")

	GameState.mark_truth_discovered()
	GameState.notify_rsa_terminal_interacted(&"s3_rsa_terminal", &"decrypted")
	_assert(rsa_screen.is_terminal_open() and tree.paused, "RSATerminalScreen consumes rsa_terminal_interacted decrypted signal")
	rsa_screen._finish_decrypt_animation()
	_assert(rsa_screen.is_showing_dossier(), "RSATerminalScreen shows DOI dossier + Gatoruja diagram")
	_assert(rsa_screen.get_node_or_null(^"Root/PanelRoot/ConfrontButton") == null, "RSATerminalScreen no longer exposes ConfrontButton shortcut")
	_assert(
		rsa_screen._agi_log_label.text.find("SEM FOME") == -1
		and rsa_screen._agi_log_label.text.find("CURTO-CIRCUITO") == -1,
		"RSATerminalScreen uses production diegetic tone (no parenthetical spoilers)"
	)
	rsa_screen.close_terminal()
	_assert(not rsa_screen.is_terminal_open() and not tree.paused and get_viewport().gui_get_focus_owner() == null, "Closing decrypted CRT restores unpaused state and null focus")
	await tree.process_frame
	_assert(not hostile_ctrl.is_encounter_active(), "Closing decrypted CRT does NOT trigger HOSTILE")

	# Trigger Fim 3 boss fight via GuideManager (no CRT shortcut)
	GuideManager.trigger_hostile_mode(Vector2.ZERO)

	# Wait for deferred trigger_hostile_mode / signal delivery
	await tree.process_frame
	await tree.process_frame

	# 6. Physical HostileDialogBox boss fight in world space
	_assert(hostile_ctrl.is_encounter_active(), "Confronting Guide on decrypted CRT triggers Fim 3 HostileEncounterController")
	var core: HostileDialogBox = hostile_ctrl.get_core_box()
	_assert(core != null and not _has_canvas_layer_ancestor(core), "HostileCoreBox lives in world space (NOT inside CanvasLayer)")
	_assert(core.collision_layer == 32 and core.collision_mask == 1, "HostileCoreBox physics: layer=32 (Hostile_UI), mask=1 (World_Solid)")

	var dmg_area: Area2D = core.get_node(^"DamageHitbox") as Area2D
	_assert(
		dmg_area.collision_layer == 0 and dmg_area.collision_mask == 2 and not dmg_area.monitorable and not core.is_attack_hitbox_active(),
		"HostileCoreBox DamageHitbox isolated (layer=0, mask=2, monitorable=false, disabled outside ATTACK)"
	)
	_check_passthrough_controls(core, "HostileCoreBox")

	# Verify HostileDialogBox never pushes Player into walls or floor during ATTACK
	var player_node: Player = main_node.get_node(^"Player") as Player
	var prev_player_pos: Vector2 = player_node.global_position
	var prev_core_pos: Vector2 = core.global_position

	player_node.respawn_at(Vector2(39.0, 208.0))
	core.global_position = Vector2(115.0, 194.0)
	core._enter_state(HostileDialogBox.BossState.ATTACK)
	core._attack_vector = Vector2(-220.0, 0.0)
	for _i: int in range(30):
		await tree.physics_frame
	_assert(player_node.global_position.x >= 38.5, "HostileCoreBox horizontal charge does not push Player into left wall (x=%.2f)" % player_node.global_position.x)
	_assert(player_node.health < 100.0, "HostileCoreBox horizontal charge deals contact damage without clipping")

	player_node.respawn_at(Vector2(200.0, 208.0))
	core.global_position = Vector2(200.0, 150.0)
	core._enter_state(HostileDialogBox.BossState.ATTACK)
	core._attack_vector = Vector2(0.0, 250.0)
	for _i: int in range(30):
		await tree.physics_frame
	_assert(player_node.global_position.y <= 208.5, "HostileCoreBox downward slam does not push Player through floor (y=%.2f)" % player_node.global_position.y)
	_assert(player_node.health < 100.0, "HostileCoreBox downward slam deals contact damage without clipping")

	player_node.respawn_at(prev_player_pos)
	core.global_position = prev_core_pos
	core._enter_state(HostileDialogBox.BossState.HOVER_PATROL)
	await tree.physics_frame

	# Hit Core 4 times via pulse_cast receiver contract and verify all 3 crack stages
	var origin: Vector2 = core.global_position + Vector2(-30.0, 0.0)
	core.receive_correction_pulse(origin)
	_assert(core.current_hp == 3 and core.get_crack_stage() == 1 and core.get_active_box_texture().resource_path.ends_with("box_boss_damaged_1.png"), "Core pulse #1 -> crack stage 1")

	core._hit_invuln_timer = 0.0
	core.receive_correction_pulse(origin)
	_assert(core.current_hp == 2 and core.get_crack_stage() == 2 and core.get_active_box_texture().resource_path.ends_with("box_boss_damaged_2.png"), "Core pulse #2 -> crack stage 2")
	_assert(hostile_ctrl.get_active_minions().size() >= 2, "Core HP<=2 spawns second escort popup")

	core._hit_invuln_timer = 0.0
	core.receive_correction_pulse(origin)
	_assert(core.current_hp == 1 and core.get_crack_stage() == 3 and core.get_active_box_texture().resource_path.ends_with("box_boss_damaged_3.png"), "Core pulse #3 -> crack stage 3")

	core._hit_invuln_timer = 0.0
	core.receive_correction_pulse(origin)
	await tree.process_frame
	_assert(not hostile_ctrl.is_encounter_active() and hostile_ctrl.get_active_minions().is_empty(), "Core pulse #4 destroys Core and shatters remaining popups")
	_assert(not ending_screen.visible, "Destroying Core does NOT open any popup immediately")

	# 7. Post-Guide death state: Guide terminated, all Guide/Player GUI hidden, true colors NOT revealed yet
	_assert(GuideManager.is_terminated, "GuideManager.is_terminated == true")
	_assert(not guide_overlay.visible, "GuideOverlay turned OFF when Guide dies")
	_assert(not guide_hud.visible and not guide_hud.is_dialog_visible(), "GuideHUD hidden when Guide dies")
	_assert(not player_hud.visible, "PlayerHUD hidden when Guide dies")
	_assert(sector_parallax.current_climate_label != "FIM 3 (#FFFFFF)", "World does NOT reveal #FFFFFF colors yet upon Guide death")

	# Verify Guide stays terminated across room/phase changes
	TimeManager.set_phase(TimeManager.Phase.NIGHT)
	GameState.set_current_room(&"s2_surface_west", GameState.SectorId.SURFACE, Rect2(2160, -480, 1296, 240))
	await tree.process_frame
	_assert(GuideManager.is_terminated and GuideManager.is_offline, "Guide stays permanently terminated after room/phase changes")

	# 8. Critical Crash Window at 100% Nexus completion
	GameState.mark_nexus_restoration_completed()
	ending_screen.suppress_quit_for_test = true
	ending_screen.present_critical_crash_ending()
	await tree.process_frame
	_assert(sector_parallax.current_climate_label == "FIM 3 (#FFFFFF)", "SectorParallax switches to FIM 3 (#FFFFFF) at 100% completion")
	_assert(ending_screen.is_crash_visible() and is_equal_approx(ending_screen._white_overlay.color.a, 0.35), "Critical crash ending shows 35% white overlay and crash window")
	ending_screen._on_terminate_pressed()
	await tree.process_frame
	_assert(not GuideManager.is_terminated and GameState.nexus_restoration_percent == 0, "Encerrar Programa resets game state cleanly")

	# Summary
	if _failures.is_empty():
		print("ALL_BLOCK2_6_VALIDATIONS_PASSED")
		tree.quit(0)
	else:
		printerr("BLOCK2_6_VALIDATION_FAILED (%d failures)" % _failures.size())
		tree.quit(1)
