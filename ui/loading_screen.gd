extends CanvasLayer

signal loading_shown(message: String)
signal loading_hidden()

@onready var _root: Control = $Root
@onready var _status_label: Label = $Root/CenterPanel/StatusLabel
@onready var _sub_label: Label = $Root/CenterPanel/SubLabel

var _is_loading: bool = false
var _is_transitioning: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	visible = false
	if _root != null:
		_root.mouse_filter = Control.MOUSE_FILTER_STOP


func is_loading() -> bool:
	return _is_loading


func show_loading(message: String = "CARREGANDO...", subtitle: String = "SINCRONIZANDO SETORES DE ALPHA-5") -> void:
	_is_loading = true
	if _status_label != null:
		_status_label.text = message
	if _sub_label != null:
		_sub_label.text = subtitle
	visible = true
	loading_shown.emit(message)


func hide_loading() -> void:
	if not _is_loading and not visible:
		return
	_is_loading = false
	_is_transitioning = false
	visible = false
	loading_hidden.emit()


func transition_to_scene(
	scene_path: String,
	message: String = "CARREGANDO...",
	subtitle: String = "SINCRONIZANDO SETORES DE ALPHA-5"
) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	show_loading(message, subtitle)
	var tree: SceneTree = get_tree()
	if tree == null:
		_is_transitioning = false
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.gui_release_focus()
	tree.paused = false
	await tree.process_frame
	await tree.process_frame
	var err: Error = tree.change_scene_to_file(scene_path)
	if err != OK:
		hide_loading()


func quit_game() -> void:
	if OS.has_feature("web"):
		return
	if _is_transitioning:
		return
	_is_transitioning = true
	show_loading("ENCERRANDO...", "DESCONECTANDO TERMINAL LOCAL")
	var tree: SceneTree = get_tree()
	if tree == null:
		_is_transitioning = false
		return
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.gui_release_focus()
	tree.paused = false
	await tree.process_frame
	tree.quit()
