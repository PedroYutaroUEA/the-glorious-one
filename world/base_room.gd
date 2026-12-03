class_name BaseRoom
extends Node2D

signal transition_triggered(from_room: BaseRoom, transition: RoomTransition, player_body: Node2D)

const TILE_SOLID: Vector2i = Vector2i(0, 0)
const TILE_WATER: Vector2i = Vector2i(1, 0)
const TILE_BACKGROUND: Vector2i = Vector2i(2, 0)

@export var room_id: StringName = &"room_default"
@export var sector: GameState.SectorId = GameState.SectorId.CAPSULE
@export var room_size: Vector2 = Vector2(1280.0, 720.0)
@export var is_sheltered: bool = true
@export var use_procedural_gen: bool = false

@onready var background_layer: TileMapLayer = $BackgroundLayer
@onready var terrain_layer: TileMapLayer = $TerrainLayer
@onready var hazard_layer: TileMapLayer = $HazardLayer
@onready var entities_container: Node2D = $Entities
@onready var spawn_points_container: Node2D = $SpawnPoints
@onready var transitions_container: Node2D = $Transitions

var is_active: bool = false


func _ready() -> void:
	for child: Node in transitions_container.get_children():
		var transition: RoomTransition = child as RoomTransition
		if transition != null:
			transition.triggered.connect(_on_transition_triggered)


func get_world_bounds() -> Rect2:
	return Rect2(global_position, room_size)


func get_room_seed() -> int:
	return GameState.get_room_seed(room_id)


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


func configure_edge_transition(
	edge_name: StringName,
	target_room: StringName,
	exit_dir: Vector2,
	target_spawn: StringName = &""
) -> void:
	var transition: RoomTransition = transitions_container.get_node_or_null(NodePath(String(edge_name))) as RoomTransition
	if transition == null:
		return
	transition.target_room_id = target_room
	transition.target_spawn_id = target_spawn
	transition.exit_direction = exit_dir
	transition.set_enabled(target_room != &"")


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
