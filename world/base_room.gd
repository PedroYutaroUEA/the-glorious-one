class_name BaseRoom
extends Node2D

signal transition_triggered(from_room: BaseRoom, transition: RoomTransition, player_body: Node2D)

enum FGProfile {
	NONE,
	FG_BOX,
	FG_VERTICAL_SHAFT,
	FG_HORIZONTAL_CORRIDOR,
}

const TILE_SOLID: Vector2i = Vector2i(0, 0)
const TILE_WATER: Vector2i = Vector2i(1, 0)
const TILE_BACKGROUND: Vector2i = Vector2i(2, 0)

@export var room_id: StringName = &"room_default"
@export var sector: GameState.SectorId = GameState.SectorId.CAPSULE
@export var room_size: Vector2 = Vector2(1280.0, 720.0)
@export var is_sheltered: bool = true
@export var use_procedural_gen: bool = false
@export var has_foreground: bool = false
@export var fg_profile: FGProfile = FGProfile.NONE
@export var bg_variant_override: int = -1
@export var is_signal_dead_zone: bool = false
@export var use_room_tint_override: bool = false
@export var room_tint_color: Color = Color(0.56, 0.64, 0.72, 1.0)

@onready var background_layer: TileMapLayer = $BackgroundLayer
@onready var terrain_layer: TileMapLayer = $TerrainLayer
@onready var hazard_layer: TileMapLayer = $HazardLayer
@onready var entities_container: Node2D = $Entities
@onready var spawn_points_container: Node2D = $SpawnPoints
@onready var transitions_container: Node2D = $Transitions

var is_active: bool = false
var no_drop_local_rects: Array[Rect2] = []


func _ready() -> void:
	sync_transition_bounds()
	for child: Node in transitions_container.get_children():
		var transition: RoomTransition = child as RoomTransition
		if transition != null:
			transition.triggered.connect(_on_transition_triggered)


func sync_transition_bounds() -> void:
	var half_w: float = room_size.x * 0.5
	var half_h: float = room_size.y * 0.5
	_update_edge_shape(&"TransitionLeft", Vector2(4.0, half_h), Vector2(8.0, room_size.y))
	_update_edge_shape(&"TransitionRight", Vector2(room_size.x - 4.0, half_h), Vector2(8.0, room_size.y))
	_update_edge_shape(&"TransitionTop", Vector2(half_w, 4.0), Vector2(room_size.x, 8.0))
	_update_edge_shape(&"TransitionBottom", Vector2(half_w, room_size.y - 4.0), Vector2(room_size.x, 8.0))


func _update_edge_shape(edge_name: StringName, pos: Vector2, shape_size: Vector2) -> void:
	var transition: RoomTransition = transitions_container.get_node_or_null(NodePath(String(edge_name))) as RoomTransition
	if transition == null:
		return
	transition.position = pos
	var col_shape: CollisionShape2D = transition.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	if col_shape == null:
		return
	var rect: RectangleShape2D = col_shape.shape as RectangleShape2D
	if rect == null:
		rect = RectangleShape2D.new()
	else:
		rect = rect.duplicate() as RectangleShape2D
	rect.size = shape_size
	col_shape.shape = rect


func get_world_bounds() -> Rect2:
	return Rect2(global_position, room_size)


func clear_no_drop_rects() -> void:
	no_drop_local_rects.clear()


func add_no_drop_rect(local_rect: Rect2) -> void:
	no_drop_local_rects.append(local_rect)


func get_no_drop_world_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Rect2 in no_drop_local_rects:
		out.append(Rect2(global_position + r.position, r.size))
	return out


func get_room_seed() -> int:
	return GameState.get_room_seed(room_id)


func get_effective_fg_profile() -> FGProfile:
	if not has_foreground:
		return FGProfile.NONE
	return fg_profile


func uses_static_camera() -> bool:
	return has_foreground and fg_profile == FGProfile.FG_BOX


func get_spawn_position(spawn_name: StringName = &"default") -> Vector2:
	var marker: Marker2D = spawn_points_container.get_node_or_null(NodePath(String(spawn_name))) as Marker2D
	if marker != null:
		return marker.global_position
	var fallback: Marker2D = spawn_points_container.get_node_or_null(^"default") as Marker2D
	if fallback != null:
		return fallback.global_position
	return global_position + room_size * 0.5


func set_room_active(active: bool) -> void:
	is_active = active
	entities_container.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func set_spawn_point(spawn_name: StringName, local_pos: Vector2) -> Marker2D:
	var marker_name: String = String(spawn_name)
	var marker: Marker2D = spawn_points_container.get_node_or_null(NodePath(marker_name)) as Marker2D
	if marker == null:
		marker = Marker2D.new()
		marker.name = marker_name
		spawn_points_container.add_child(marker)
	marker.position = local_pos
	return marker


func configure_edge_transition(
	edge_name: StringName,
	target_room: StringName,
	exit_dir: Vector2,
	target_spawn: StringName = &"",
	entry_inset_px: float = 20.0
) -> void:
	var transition: RoomTransition = transitions_container.get_node_or_null(NodePath(String(edge_name))) as RoomTransition
	if transition == null:
		return
	transition.target_room_id = target_room
	transition.target_spawn_id = target_spawn
	transition.exit_direction = exit_dir
	transition.entry_inset_px = entry_inset_px
	transition.set_enabled(target_room != &"")


func configure_custom_transition(
	transition_name: StringName,
	local_pos: Vector2,
	shape_size: Vector2,
	target_room: StringName,
	exit_dir: Vector2,
	target_spawn: StringName = &"",
	entry_inset_px: float = 20.0
) -> RoomTransition:
	var t_name: String = String(transition_name)
	var transition: RoomTransition = transitions_container.get_node_or_null(NodePath(t_name)) as RoomTransition
	if transition == null:
		transition = RoomTransition.new()
		transition.name = t_name
		var col_shape: CollisionShape2D = CollisionShape2D.new()
		col_shape.name = "CollisionShape2D"
		var rect_shape: RectangleShape2D = RectangleShape2D.new()
		rect_shape.size = shape_size
		col_shape.shape = rect_shape
		transition.add_child(col_shape)
		transitions_container.add_child(transition)
	else:
		var existing_shape: CollisionShape2D = transition.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
		if existing_shape != null:
			var rect_dup: RectangleShape2D = RectangleShape2D.new()
			rect_dup.size = shape_size
			existing_shape.shape = rect_dup

	transition.position = local_pos
	transition.target_room_id = target_room
	transition.target_spawn_id = target_spawn
	transition.exit_direction = exit_dir
	transition.entry_inset_px = entry_inset_px
	if not transition.triggered.is_connected(_on_transition_triggered):
		transition.triggered.connect(_on_transition_triggered)
	transition.set_enabled(target_room != &"")
	return transition


func set_terrain_tileset(tileset: TileSet) -> void:
	background_layer.tile_set = tileset
	terrain_layer.tile_set = tileset


func paint_terrain_cells(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		return
	terrain_layer.set_cells_terrain_connect(cells, 0, 0)


func paint_one_way_platform(start_cell: Vector2i, width_tiles: int) -> void:
	if width_tiles <= 0:
		return
	for idx: int in range(width_tiles):
		var atlas_col: int = 1
		if width_tiles == 1 or idx == 0:
			atlas_col = 0
		elif idx == width_tiles - 1:
			atlas_col = 2
		terrain_layer.set_cell(start_cell + Vector2i(idx, 0), 0, Vector2i(atlas_col, 3))


func paint_decorative_tile(cell: Vector2i, deco_row: int) -> void:
	var clamped_row: int = clampi(deco_row, 0, 2)
	background_layer.set_cell(cell, 0, Vector2i(3, clamped_row))


func paint_water_basin(origin_cell: Vector2i, size_cells: Vector2i) -> void:
	if size_cells.x <= 0 or size_cells.y <= 0:
		return
	for x_offset: int in range(size_cells.x):
		for y_offset: int in range(size_cells.y):
			var atlas_coords: Vector2i = Vector2i(0, 0) if y_offset == 0 else Vector2i(0, 1)
			hazard_layer.set_cell(origin_cell + Vector2i(x_offset, y_offset), 0, atlas_coords)


func paint_rect(
	layer: TileMapLayer,
	origin_cell: Vector2i,
	size_cells: Vector2i,
	atlas_coords: Vector2i,
	source_id: int = 0
) -> void:
	for x_offset: int in range(size_cells.x):
		for y_offset: int in range(size_cells.y):
			layer.set_cell(origin_cell + Vector2i(x_offset, y_offset), source_id, atlas_coords)


func clear_rect(layer: TileMapLayer, origin_cell: Vector2i, size_cells: Vector2i) -> void:
	for x_offset: int in range(size_cells.x):
		for y_offset: int in range(size_cells.y):
			layer.erase_cell(origin_cell + Vector2i(x_offset, y_offset))


func _on_transition_triggered(transition: RoomTransition, player_body: Node2D) -> void:
	transition_triggered.emit(self, transition, player_body)
