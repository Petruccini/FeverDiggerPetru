## Main.gd
## Entry point for the game scene.
## Handles camera pan and wires up top-level systems.
extends Node2D

@onready var world_grid: WorldGrid = $WorldGrid
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	GameManager.start_game()
	# Center camera on the surface of the world at startup.
	camera.position = Vector2(
		world_grid.grid_width * WorldGrid.TILE_SIZE * 0.5,
		world_grid.grid_height * WorldGrid.TILE_SIZE * 0.5
	)

func _process(delta: float) -> void:
	_handle_camera_movement(delta)

func _unhandled_input(event: InputEvent) -> void:
	# Break tile on left click (demo interaction).
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var viewport_half: Vector2 = get_viewport().get_visible_rect().size * 0.5
			var world_pos: Vector2 = camera.get_screen_center_position() + (mb.position - viewport_half)
			var grid_pos := world_grid.world_to_grid(world_pos)
			world_grid.break_tile(grid_pos.x, grid_pos.y)


func _handle_camera_movement(delta: float) -> void:
	var direction := Vector2.ZERO
	if Input.is_action_pressed("ui_up"):
		direction.y -= 1.0
	if Input.is_action_pressed("ui_down"):
		direction.y += 1.0
	camera.position += direction * delta * 200.0
