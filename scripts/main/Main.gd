## Main.gd
## Entry point for the game scene.
## Positions the drill capsule on the world surface at startup.

extends Node2D

const MAX_DEBRIS: int        = 30
const DEBRIS_SIZE_FACTOR: float = 0.5   ## debris side = TILE_SIZE * this
const DEBRIS_IMPULSE_X: float   = 40.0  ## ± horizontal kick (units/s)
const DEBRIS_IMPULSE_Y_MIN: float = 20.0
const DEBRIS_IMPULSE_Y_MAX: float = 80.0

@onready var world_grid: WorldGrid    = $WorldGrid
@onready var drill_capsule: DrillCapsule = $DrillCapsule

var _debris_list: Array[TileDebris] = []


func _ready() -> void:
	GameManager.start_game()
	drill_capsule.world_grid = world_grid
	world_grid.tile_excavated.connect(_on_tile_excavated)
	# Place the capsule one tile above the grass surface, horizontally centered.
	var grass_row := world_grid.grid_height / 4
	var center_x  := world_grid.grid_width / 2
	drill_capsule.position = world_grid.grid_to_world_center(Vector2i(center_x, grass_row - 20))


func _on_tile_excavated(pos: Vector2i, tile: WorldGrid.TileType, mass: float) -> void:
	GameManager.add_mass(mass)
	_spawn_debris(pos, tile)


func _spawn_debris(grid_pos: Vector2i, tile: WorldGrid.TileType) -> void:
	# Purge stale refs (debris freed by their own lifetime timer).
	while _debris_list.size() > 0 and not is_instance_valid(_debris_list[0]):
		_debris_list.pop_front()

	# Evict the oldest if at cap.
	if _debris_list.size() >= MAX_DEBRIS:
		_debris_list.pop_front().queue_free()

	var debris := TileDebris.new()
	add_child(debris)
	_debris_list.append(debris)
	debris.position = world_grid.grid_to_world_center(grid_pos)
	var color: Color  = WorldGrid.TILE_DATA[tile]["color"]
	var size: float   = WorldGrid.TILE_SIZE * DEBRIS_SIZE_FACTOR
	var tile_world := world_grid.grid_to_world_center(grid_pos)
	var y_dir := signf(drill_capsule.position.y - tile_world.y)
	if y_dir == 0.0:
		y_dir = -1.0
	var impulse := Vector2(
		randf_range(-DEBRIS_IMPULSE_X, DEBRIS_IMPULSE_X),
		y_dir * randf_range(DEBRIS_IMPULSE_Y_MIN, DEBRIS_IMPULSE_Y_MAX)
	)
	debris.setup(color, size, world_grid, impulse, drill_capsule)
