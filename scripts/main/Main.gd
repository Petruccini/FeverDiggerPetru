## Main.gd
## Entry point for the game scene.
## Positions the drill capsule on the world surface at startup.

extends Node2D

@onready var world_grid: WorldGrid = $WorldGrid
@onready var drill_capsule: DrillCapsule = $DrillCapsule


func _ready() -> void:
	GameManager.start_game()
	drill_capsule.world_grid = world_grid
	world_grid.tile_excavated.connect(_on_tile_excavated)
	# Place the capsule one tile above the grass surface, horizontally centered.
	var grass_row := world_grid.grid_height / 4
	var center_x  := world_grid.grid_width / 2
	drill_capsule.position = world_grid.grid_to_world_center(Vector2i(center_x, grass_row - 20))


func _on_tile_excavated(_pos: Vector2i, _tile: WorldGrid.TileType, mass: float) -> void:
	GameManager.add_mass(mass)
