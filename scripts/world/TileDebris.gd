## TileDebris.gd
## Small physics fragment spawned when a tile is excavated.
## Falls under gravity, collides with world tiles and the drill capsule, then frees itself.
class_name TileDebris
extends Node2D

const LIFETIME: float        = 10.0
const GRAVITY: float         = 300.0
const RESTITUTION: float     = 0.35
const FRICTION: float        = 0.65
const REST_THRESHOLD: float  = 1.0    ## speed² below which the debris is considered at rest
const ANGULAR_MAX: float     = 8.0   ## max initial angular velocity (rad/s)
const ANGULAR_DAMPING: float = 0.80  ## spin multiplier applied on each bounce
const GHOST_DURATION: float  = 0.20  ## seconds of free-fall with no collision after spawn

var _color: Color
var _half: float              ## half-size, cached once in setup()
var _velocity: Vector2
var _angular_velocity: float
var _ghost_time: float = 0.0
var _world_grid: WorldGrid
var _drill_capsule: Node2D = null
var _resting: bool = false
var _timer: SceneTreeTimer


func setup(color: Color, size: float, world_grid: WorldGrid, impulse: Vector2, drill_capsule: Node2D = null) -> void:
	_color         = color
	_half          = size * 0.5
	_world_grid    = world_grid
	_drill_capsule = drill_capsule
	_velocity      = impulse
	_ghost_time    = GHOST_DURATION
	var spin_sign: float = sign(impulse.x) if impulse.x != 0.0 else (1.0 if randf() > 0.5 else -1.0)
	_angular_velocity = spin_sign * randf_range(ANGULAR_MAX * 0.4, ANGULAR_MAX)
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

	# Ghost phase: pass freely through tiles for a moment after spawn
	# so the debris sinks into the freshly excavated space before colliding.
	if _ghost_time > 0.0:
		_ghost_time -= delta
		position += _velocity * delta
		rotation  += _angular_velocity * delta
		return

	var ts: float = float(WorldGrid.TILE_SIZE)

	# If the debris center is inside a solid tile (e.g. after ghost phase), push it out
	# in the direction of travel so it exits toward the capsule.
	var center_tile := _world_grid.world_to_grid(position)
	if WorldGrid.is_solid(_world_grid.get_tile(center_tile.x, center_tile.y)):
		if _velocity.y >= 0.0:
			position.y = float(center_tile.y + 1) * ts + _half + 0.5
		else:
			position.y = float(center_tile.y) * ts - _half - 0.5
		_velocity.y = 0.0

	var next_pos := position + _velocity * delta

	# ── Drill capsule collision ────────────────────────────────────────────────
	if _drill_capsule != null and is_instance_valid(_drill_capsule):
		var to_debris := next_pos - _drill_capsule.position
		var dist      := to_debris.length()
		var min_dist  := DrillCapsule.BODY_RADIUS + _half
		if dist < min_dist:
			var normal        := to_debris.normalized() if dist > 0.01 else Vector2.UP
			next_pos           = _drill_capsule.position + normal * (min_dist + 1.0)
			_velocity          = _velocity.bounce(normal) * RESTITUTION
			_angular_velocity *= ANGULAR_DAMPING
			_resting           = false

	# ── Bottom collision — snap to tile surface ────────────────────────────────
	var bottom := _world_grid.world_to_grid(next_pos + Vector2(0.0, _half))
	if WorldGrid.is_solid(_world_grid.get_tile(bottom.x, bottom.y)):
		next_pos.y        = float(bottom.y) * ts - _half - 0.5
		_velocity.y       = -abs(_velocity.y) * RESTITUTION
		_velocity.x       *= FRICTION
		_angular_velocity *= ANGULAR_DAMPING

	# ── Horizontal collision — snap to tile edge ───────────────────────────────
	if _velocity.x != 0.0:
		var sx: float = sign(_velocity.x)
		var side      := _world_grid.world_to_grid(next_pos + Vector2(_half * sx, 0.0))
		if WorldGrid.is_solid(_world_grid.get_tile(side.x, side.y)):
			# sx > 0: right edge hits left face of tile  → snap right edge to side.x * ts
			# sx < 0: left edge hits right face of tile  → snap left edge to (side.x+1) * ts
			if sx > 0.0:
				next_pos.x = float(side.x) * ts - _half - 0.5
			else:
				next_pos.x = float(side.x + 1) * ts + _half + 0.5
			_velocity.x       = -_velocity.x * RESTITUTION
			_angular_velocity *= ANGULAR_DAMPING

	position  = next_pos
	rotation += _angular_velocity * delta

	# Only rest when a solid tile is directly below — prevents freezing mid-air.
	if _velocity.length_squared() < REST_THRESHOLD * REST_THRESHOLD:
		var ground := _world_grid.world_to_grid(position + Vector2(0.0, _half + 2.0))
		if WorldGrid.is_solid(_world_grid.get_tile(ground.x, ground.y)):
			_resting = true


func _draw() -> void:
	draw_rect(Rect2(-_half, -_half, _half * 2.0, _half * 2.0), _color)
