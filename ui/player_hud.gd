class_name PlayerHUD
extends CanvasLayer

const COLOR_CHARGE_HIGH: Color = Color("#5CF2FF")
const COLOR_CHARGE_MID: Color = Color("#FFD166")
const COLOR_CHARGE_LOW: Color = Color("#FF4D4D")
const COLOR_BORDER: Color = Color("#3D5A73")
const COLOR_TEXT_LIGHT: Color = Color("#E6FAFF")
const COLOR_DOC_ACTIVE: Color = Color("#47D18C")
const COLOR_DAY_BAR: Color = Color("#FFD166")
const COLOR_NIGHT_BAR: Color = Color("#5C6E9E")
const COLOR_FREE_BAR: Color = Color("#58F287")
const COLOR_DIM_ICON: Color = Color(0.28, 0.35, 0.42, 0.38)
const COLOR_PULSE_READY: Color = Color("#58F287")
const COLOR_PULSE_LOW: Color = Color("#FFD166")
const COLOR_PULSE_LOCKED: Color = Color("#FF4D4D")
const COLOR_SLOT_SELECTED: Color = Color(1.0, 0.92, 0.48, 1.0)
const COLOR_RELIC_ACTIVE: Color = Color("#F5B841")

const BATTERY_TRACK_WIDTH: float = 216.0
const STAMINA_TRACK_WIDTH: float = 216.0
const PULSE_TRACK_WIDTH: float = 216.0
const SOLAR_TRACK_WIDTH: float = 126.0

@onready var _root: Control = $Root
@onready var _battery_fill: ColorRect = $Root/BatteryGroup/BatteryTrack/BatteryFill
@onready var _battery_percent: Label = $Root/BatteryGroup/BatteryPercent
@onready var _battery_icon: TextureRect = $Root/BatteryGroup/BatteryIcon
@onready var _stamina_fill: ColorRect = $Root/BatteryGroup/StaminaTrack/StaminaFill
@onready var _pulse_fill: ColorRect = $Root/BatteryGroup/PulseTrack/PulseFill

@onready var _key_slot_bg: NinePatchRect = $Root/KeyItemsGroup/QuantumKeySlot/SlotBg
@onready var _key_icon: TextureRect = $Root/KeyItemsGroup/QuantumKeySlot/KeyIcon
@onready var _key_tag: Label = $Root/KeyItemsGroup/QuantumKeySlot/KeyTag
@onready var _pendrive_slot_bg: NinePatchRect = $Root/KeyItemsGroup/PendriveSlot/SlotBg
@onready var _pendrive_icon: TextureRect = $Root/KeyItemsGroup/PendriveSlot/PendriveIcon
@onready var _pendrive_count: Label = $Root/KeyItemsGroup/PendriveSlot/PendriveCount
@onready var _access_slot_bg: NinePatchRect = $Root/KeyItemsGroup/AccessModuleSlot/SlotBg
@onready var _access_icon: TextureRect = $Root/KeyItemsGroup/AccessModuleSlot/AccessIcon
@onready var _access_tag: Label = $Root/KeyItemsGroup/AccessModuleSlot/AccessTag
@onready var _relic_slot_bg: NinePatchRect = $Root/KeyItemsGroup/RelicSlot/SlotBg
@onready var _relic_icon: TextureRect = $Root/KeyItemsGroup/RelicSlot/RelicIcon
@onready var _relic_count: Label = $Root/KeyItemsGroup/RelicSlot/RelicCount
@onready var _selected_item_label: Label = $Root/KeyItemsGroup/SelectedItemLabel
@onready var _inventory_controls_label: Label = $Root/KeyItemsGroup/InventoryControlsLabel

@onready var _clock_icon: TextureRect = $Root/ClockSignalGroup/ClockIcon
@onready var _phase_label: Label = $Root/ClockSignalGroup/PhaseLabel
@onready var _solar_fill: ColorRect = $Root/ClockSignalGroup/SolarTrack/SolarFill
@onready var _signal_block: Control = $Root/ClockSignalGroup/SignalBlock
@onready var _signal_icon: TextureRect = $Root/ClockSignalGroup/SignalBlock/SignalIcon
@onready var _signal_label: Label = $Root/ClockSignalGroup/SignalBlock/SignalLabel

var _current_hp_ratio: float = 1.0
var _pulse_clock: float = 0.0
var _ending_three_active: bool = false
var _clock_atlas: AtlasTexture = null
var _signal_atlas: AtlasTexture = null


func _ready() -> void:
	_enforce_passthrough_controls(_root)
	_clock_atlas = _clock_icon.texture as AtlasTexture
	_signal_atlas = _signal_icon.texture as AtlasTexture

	GameState.player_health_changed.connect(_on_player_health_changed)
	GameState.player_stamina_changed.connect(_on_player_stamina_changed)
	GameState.player_pulse_energy_changed.connect(_on_player_pulse_energy_changed)
	GameState.quantum_key_acquired.connect(_on_quantum_key_acquired)
	GameState.access_module_acquired.connect(_on_access_module_acquired)
	GameState.document_collected.connect(_on_document_collected)
	GameState.relic_collected.connect(_on_relic_collected)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.selected_item_changed.connect(_on_selected_item_changed)
	GameState.ending_triggered.connect(_on_ending_triggered)

	TimeManager.time_updated.connect(_on_time_updated)
	TimeManager.phase_changed.connect(_on_phase_changed)

	GuideManager.signal_integrity_changed.connect(_on_signal_integrity_changed)
	GuideManager.guide_mode_changed.connect(_on_guide_mode_changed)
	GuideManager.guide_os_terminated.connect(_on_guide_os_terminated)

	_ending_three_active = (
		GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE
		or GuideManager.is_terminated
	)
	_sync_all()


func _process(delta: float) -> void:
	if _current_hp_ratio <= 0.30:
		_pulse_clock += delta * 9.0
		var blink: float = 0.55 + 0.45 * sin(_pulse_clock)
		_battery_fill.modulate = Color(1.0, blink, blink, 1.0)
		_battery_icon.modulate = Color(1.0, 0.45 + 0.45 * blink, 0.45 + 0.45 * blink, 1.0)
	else:
		_pulse_clock = 0.0
		if _battery_fill.modulate != Color.WHITE:
			_battery_fill.modulate = Color.WHITE
		if _battery_icon.modulate != Color.WHITE:
			_battery_icon.modulate = Color.WHITE


func _sync_all() -> void:
	_on_player_health_changed(100.0, 100.0)
	_on_player_stamina_changed(100.0, 100.0)
	_on_player_pulse_energy_changed(100.0, 100.0, false)
	_sync_key_items()
	_sync_clock(TimeManager.get_normalized_time(), TimeManager.current_phase)
	_sync_signal()


func _on_player_health_changed(current_hp: float, max_hp: float) -> void:
	var ratio: float = clampf(current_hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_current_hp_ratio = ratio
	# Snap width to multiple of 3px to stay pixel-grid aligned
	var raw_w: float = BATTERY_TRACK_WIDTH * ratio
	var snapped_w: float = floorf(raw_w / 3.0) * 3.0
	if ratio > 0.0 and snapped_w < 3.0:
		snapped_w = 3.0
	_battery_fill.size.x = snapped_w

	var bar_color: Color = _compute_charge_color(ratio)
	_battery_fill.color = bar_color
	_battery_percent.text = "%d%%" % int(roundf(ratio * 100.0))
	_battery_percent.add_theme_color_override(&"font_color", bar_color)


func _on_player_stamina_changed(current_stamina: float, max_stamina: float) -> void:
	var ratio: float = clampf(current_stamina / maxf(max_stamina, 1.0), 0.0, 1.0)
	var snapped_w: float = floorf((STAMINA_TRACK_WIDTH * ratio) / 3.0) * 3.0
	_stamina_fill.size.x = snapped_w


func _on_player_pulse_energy_changed(
	current_energy: float,
	max_energy: float,
	regen_locked: bool
) -> void:
	if _pulse_fill == null:
		return
	var ratio: float = clampf(current_energy / maxf(max_energy, 1.0), 0.0, 1.0)
	var snapped_w: float = floorf((PULSE_TRACK_WIDTH * ratio) / 3.0) * 3.0
	if ratio > 0.0 and snapped_w < 3.0:
		snapped_w = 3.0
	_pulse_fill.size.x = snapped_w
	if regen_locked:
		_pulse_fill.color = COLOR_PULSE_LOCKED
	elif ratio < 0.35:
		_pulse_fill.color = COLOR_PULSE_LOW
	else:
		_pulse_fill.color = COLOR_PULSE_READY


func _on_quantum_key_acquired() -> void:
	_sync_key_items()


func _on_access_module_acquired() -> void:
	_sync_key_items()


func _on_document_collected(_doc_id: StringName, _title: String, _doi: String, _total: int) -> void:
	_sync_key_items()


func _on_relic_collected(_relic_id: StringName, _relic_data: Dictionary, _total: int) -> void:
	_sync_key_items()


func _on_inventory_changed() -> void:
	_sync_key_items()


func _on_selected_item_changed(_selected_entry: Dictionary, _selected_index: int, _total_items: int) -> void:
	_sync_key_items()


func _sync_key_items() -> void:
	if GameState.has_quantum_key:
		_key_icon.modulate = Color.WHITE
		_key_tag.text = "CHAVE OK"
		_key_tag.add_theme_color_override(&"font_color", COLOR_CHARGE_HIGH)
	else:
		_key_icon.modulate = COLOR_DIM_ICON
		_key_tag.text = "CHAVE --"
		_key_tag.add_theme_color_override(&"font_color", COLOR_BORDER)

	var doc_count: int = GameState.get_collected_document_count()
	if doc_count > 0:
		_pendrive_icon.modulate = Color.WHITE
		_pendrive_count.text = "DOC x%d" % doc_count
		_pendrive_count.add_theme_color_override(&"font_color", COLOR_DOC_ACTIVE)
	else:
		_pendrive_icon.modulate = COLOR_DIM_ICON
		_pendrive_count.text = "DOC x0"
		_pendrive_count.add_theme_color_override(&"font_color", COLOR_BORDER)

	if GameState.has_access_module:
		_access_icon.modulate = Color.WHITE
		_access_tag.text = "ACESSO OK"
		_access_tag.add_theme_color_override(&"font_color", COLOR_RELIC_ACTIVE)
	else:
		_access_icon.modulate = COLOR_DIM_ICON
		_access_tag.text = "ACESSO --"
		_access_tag.add_theme_color_override(&"font_color", COLOR_BORDER)

	var relic_count: int = GameState.get_collected_relic_count()
	if relic_count > 0:
		_relic_icon.modulate = Color.WHITE
		_relic_count.text = "REL x%d" % relic_count
		_relic_count.add_theme_color_override(&"font_color", COLOR_RELIC_ACTIVE)
	else:
		_relic_icon.modulate = COLOR_DIM_ICON
		_relic_count.text = "REL x0"
		_relic_count.add_theme_color_override(&"font_color", COLOR_BORDER)

	var selected: Dictionary = GameState.get_selected_carried_item()
	var sel_type: StringName = StringName(String(selected.get("type", ""))) if not selected.is_empty() else &""
	_key_slot_bg.modulate = COLOR_SLOT_SELECTED if sel_type == &"quantum_key" else Color.WHITE
	_pendrive_slot_bg.modulate = COLOR_SLOT_SELECTED if sel_type == &"data_document" else Color.WHITE
	_access_slot_bg.modulate = COLOR_SLOT_SELECTED if sel_type == &"access_module" else Color.WHITE
	_relic_slot_bg.modulate = COLOR_SLOT_SELECTED if sel_type == &"narrative_relic" else Color.WHITE

	if selected.is_empty():
		_selected_item_label.text = "ITEM: (vazio)"
		_selected_item_label.add_theme_color_override(&"font_color", COLOR_BORDER)
		_inventory_controls_label.text = "[X] Selecionar   [G] Soltar"
	else:
		var item_name: String = GameState.get_item_display_name(selected)
		var total_carried: int = GameState.carried_item_stack.size()
		var idx_display: int = clampi(GameState.selected_item_index + 1, 1, maxi(total_carried, 1))
		_selected_item_label.text = "ITEM (%d/%d): %s" % [idx_display, total_carried, item_name]
		_selected_item_label.add_theme_color_override(&"font_color", COLOR_CHARGE_MID if GameState.is_forbidden_item_type(sel_type) else COLOR_TEXT_LIGHT)
		if sel_type == &"narrative_relic":
			_inventory_controls_label.text = "[X] Selecionar   [G] Soltar   [I] Inspecionar"
		else:
			_inventory_controls_label.text = "[X] Selecionar   [G] Soltar"


func _on_time_updated(normalized_time: float, phase: TimeManager.Phase) -> void:
	_sync_clock(normalized_time, phase)


func _on_phase_changed(phase: TimeManager.Phase) -> void:
	_sync_clock(TimeManager.get_normalized_time(), phase)
	_sync_signal()


func _sync_clock(normalized_time: float, phase: TimeManager.Phase) -> void:
	var clamped: float = clampf(normalized_time, 0.0, 1.0)
	var snapped_w: float = floorf((SOLAR_TRACK_WIDTH * clamped) / 3.0) * 3.0
	_solar_fill.size.x = maxf(snapped_w, 3.0)

	if _ending_three_active:
		_set_atlas_frame(_clock_atlas, 2)
		_phase_label.text = "ALPHA-5 LIVRE"
		_phase_label.add_theme_color_override(&"font_color", COLOR_FREE_BAR)
		_solar_fill.color = COLOR_FREE_BAR
		return

	if phase == TimeManager.Phase.NIGHT:
		_set_atlas_frame(_clock_atlas, 1)
		_phase_label.text = "NOITE %02d" % TimeManager.day_count
		_phase_label.add_theme_color_override(&"font_color", COLOR_CHARGE_HIGH)
		_solar_fill.color = COLOR_NIGHT_BAR
	else:
		_set_atlas_frame(_clock_atlas, 0)
		_phase_label.text = "DIA %02d" % TimeManager.day_count
		_phase_label.add_theme_color_override(&"font_color", COLOR_TEXT_LIGHT)
		_solar_fill.color = COLOR_DAY_BAR


func _on_signal_integrity_changed(_integrity: float) -> void:
	_sync_signal()


func _on_guide_mode_changed(_new_mode: GuideManager.GuideMode) -> void:
	_sync_signal()


func _on_guide_os_terminated() -> void:
	_ending_three_active = true
	_sync_clock(TimeManager.get_normalized_time(), TimeManager.current_phase)
	_sync_signal()


func _on_ending_triggered(ending: GameState.EndingType) -> void:
	if ending == GameState.EndingType.PROTOCOL_RUPTURE:
		_ending_three_active = true
		_sync_clock(TimeManager.get_normalized_time(), TimeManager.current_phase)
		_sync_signal()


func _sync_signal() -> void:
	if _ending_three_active or GuideManager.is_terminated:
		_signal_block.modulate = Color(0.55, 0.65, 0.72, 0.45)
		_set_atlas_frame(_signal_atlas, 3)
		_signal_label.text = "OFF"
		_signal_label.add_theme_color_override(&"font_color", COLOR_BORDER)
		return

	_signal_block.modulate = Color.WHITE
	match GuideManager.current_mode:
		GuideManager.GuideMode.HOSTILE:
			_set_atlas_frame(_signal_atlas, 2)
			_signal_label.text = "HOSTIL"
			_signal_label.add_theme_color_override(&"font_color", COLOR_CHARGE_LOW)
		GuideManager.GuideMode.INTERFERENCE:
			_set_atlas_frame(_signal_atlas, 1)
			_signal_label.text = "%d%%" % int(roundf(GuideManager.signal_integrity))
			_signal_label.add_theme_color_override(&"font_color", COLOR_CHARGE_MID)
		GuideManager.GuideMode.OFFLINE:
			_set_atlas_frame(_signal_atlas, 3)
			_signal_label.text = "0%"
			_signal_label.add_theme_color_override(&"font_color", COLOR_BORDER)
		GuideManager.GuideMode.ALARMIST:
			_set_atlas_frame(_signal_atlas, 1)
			_signal_label.text = "ALERTA"
			_signal_label.add_theme_color_override(&"font_color", COLOR_CHARGE_MID)
		_:
			_set_atlas_frame(_signal_atlas, 0)
			_signal_label.text = "%d%%" % int(roundf(GuideManager.signal_integrity))
			_signal_label.add_theme_color_override(&"font_color", COLOR_CHARGE_HIGH)


func _compute_charge_color(ratio: float) -> Color:
	if ratio >= 0.55:
		return COLOR_CHARGE_HIGH
	if ratio >= 0.30:
		var t: float = (ratio - 0.30) / 0.25
		return COLOR_CHARGE_MID.lerp(COLOR_CHARGE_HIGH, t)
	var low_t: float = ratio / 0.30
	return COLOR_CHARGE_LOW.lerp(COLOR_CHARGE_MID, low_t)


func _set_atlas_frame(atlas: AtlasTexture, frame_idx: int) -> void:
	if atlas == null:
		return
	atlas.region = Rect2(float(frame_idx * 16), 0.0, 16.0, 16.0)


func _enforce_passthrough_controls(node: Node) -> void:
	var ctrl: Control = node as Control
	if ctrl != null:
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.focus_mode = Control.FOCUS_NONE
	for child: Node in node.get_children():
		_enforce_passthrough_controls(child)
