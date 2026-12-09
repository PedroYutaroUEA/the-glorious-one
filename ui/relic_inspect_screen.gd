class_name RelicInspectScreen
extends CanvasLayer

signal inspect_opened(relic_id: StringName)
signal inspect_closed()

@onready var _title_label: Label = $Root/PanelRoot/TitleLabel
@onready var _art_rect: TextureRect = $Root/PanelRoot/ArtFrame/ArtRect
@onready var _guide_caption_label: Label = $Root/PanelRoot/GuideBox/GuideCaption
@onready var _truth_caption_label: Label = $Root/PanelRoot/TruthBox/TruthCaption
@onready var _close_button: Button = $Root/PanelRoot/CloseButton

var _is_open: bool = false
var _opened_frame: int = -1
var _current_relic_id: StringName = &""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_inspect)
	GameState.relic_inspect_requested.connect(_on_relic_inspect_requested)


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if Engine.get_process_frames() == _opened_frame:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if (
		key_event.keycode == KEY_ESCAPE
		or event.is_action_pressed(&"interact")
		or event.is_action_pressed(&"inspect_item")
	):
		close_inspect()
		get_viewport().set_input_as_handled()


func is_inspect_open() -> bool:
	return _is_open


func get_current_relic_id() -> StringName:
	return _current_relic_id


func open_relic(relic_id: StringName, relic_data: Dictionary) -> void:
	if get_tree().paused and not _is_open:
		return
	_is_open = true
	_opened_frame = Engine.get_process_frames()
	_current_relic_id = relic_id
	_title_label.text = "ARTEFATO RECUPERADO // %s" % String(relic_data.get("title", "Desconhecido")).to_upper()
	_guide_caption_label.text = String(relic_data.get("guide_caption", "Objeto não autorizado. Descarte com [G]."))
	_truth_caption_label.text = String(relic_data.get("truth_caption", ""))

	var art_path: String = String(relic_data.get("art_path", ""))
	if not art_path.is_empty() and ResourceLoader.exists(art_path):
		var base_tex: Texture2D = load(art_path) as Texture2D
		if base_tex != null and relic_data.has("art_region"):
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = base_tex
			atlas.region = relic_data["art_region"] as Rect2
			_art_rect.texture = atlas
		else:
			_art_rect.texture = base_tex
	else:
		_art_rect.texture = null

	visible = true
	get_tree().paused = true
	get_viewport().gui_release_focus()
	inspect_opened.emit(relic_id)


func close_inspect() -> void:
	if not _is_open:
		return
	_is_open = false
	visible = false
	get_viewport().gui_release_focus()
	get_tree().paused = false
	inspect_closed.emit()


func _on_relic_inspect_requested(relic_id: StringName, relic_data: Dictionary) -> void:
	open_relic(relic_id, relic_data)
