## TileDebris.gd
## Small physics fragment spawned when a tile is excavated.
## Falls under gravity, collides with world tiles via WorldGrid, then frees itself.
class_name TileDebris
extends Node2D

const LIFETIME: float      = 10.0
const GRAVITY: float       = 300.0
const RESTITUTION: float   = 0.35
const FRICTION: float      = 0.65
const REST_THRESHOLD: float = 1.0   ## speed² below which the debris is considered at rest

var _color: Color
var _half: float            ## half-size, cached once in setup()
var _velocity: Vector2
var _world_grid: WorldGrid
var _resting: bool = false
var _timer: SceneTreeTimer


func setup(color: Color, size: float, world_grid: WorldGrid, impulse: Vector2) -> void:
	_color      = color
	_half       = size * 0.5
	_world_grid = world_grid
	_velocity   = impulse
	queue_redraw()
	_timer = get_tree().create_timer(LIFETIME)
	_timer.timeout.connect(queue_free)


func _exit_tree() -> void:
	if _timer != null:
		_timer.timeout.disconnect(queue_free)


func _process(delta: float) -> void:
	if _resting:
		return

	_velocity.y += GRAVITY * delta
	var next_pos := position + _velocity * delta

	# Bottom collision
	var bottom := _world_grid.world_to_grid(next_pos + Vector2(0.0, _half))
	if WorldGrid.is_solid(_world_grid.get_tile(bottom.x, bottom.y)):
		next_pos.y = position.y
		_velocity.y = -abs(_velocity.y) * RESTITUTION
		_velocity.x *= FRICTION

	# Horizontal collision
	if _velocity.x != 0.0:
		var side := _world_grid.world_to_grid(next_pos + Vector2(_half * sign(_velocity.x), 0.0))
		if WorldGrid.is_solid(_world_grid.get_tile(side.x, side.y)):
			next_pos.x = position.x
			_velocity.x = -_velocity.x * RESTITUTION

	position = next_pos

	if _velocity.length_squared() < REST_THRESHOLD * REST_THRESHOLD:
		_resting = true


func _draw() -> void:
	draw_rect(Rect2(-_half, -_half, _half * 2.0, _half * 2.0), _color)
