## DrillCapsule.gd
## Player-controlled drill capsule.
## Click and drag anywhere on screen to define the thrust vector.
## The whole capsule rotates to face the movement direction.
## The drill tip orbits the capsule body continuously.
##
## Collision is resolved manually against WorldGrid tiles — no physics bodies needed.

class_name DrillCapsule
extends CharacterBody2D

@export var max_speed: float = 40.0
@export var gravity: float = 60.0
@export var drill_power: float = 30.0  ## damage per second delivered to the tile at the drill tip

## Assigned by Main.gd so the capsule can query the tile grid.
var world_grid: WorldGrid = null

# --- Visual constants (world pixels, TILE_SIZE = 4) ---
const HALF_W: float  = 8.0    # 4× original — body half-width
const HALF_H: float  = 16.0   # 4× original — body half-height
const DRILL_LEN: float   = 14.4   # 12 × 1.2
const DRILL_TIP_W: float =  8.4   #  7 × 1.2
const _SKIN: float = 0.1            # inset for AABB collision corners

const COLOR_BODY  := Color(0.60, 0.65, 0.70)
const COLOR_DRILL := Color(0.85, 0.55, 0.20)

# --- Drag state ---
var _drag_active: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _thrust: Vector2 = Vector2.ZERO

# --- Rotation ---
var _facing_angle: float = PI * 0.5    # world-space angle; PI/2 = pointing down

# --- Drill vibration ---
const VIBRATION_AMP: float = 0.9      ## max pixel shake perpendicular to drill axis
var _vibration_offset: Vector2 = Vector2.ZERO
var _is_drilling_solid: bool = false


func _process(_delta: float) -> void:
	# Rotate the whole node so the body faces the movement direction.
	# Local +Y is "forward", so subtract PI/2 to align with _facing_angle.
	rotation = _facing_angle - PI * 0.5
	# Vibrate perpendicular to the drill direction when hitting solid.
	if _is_drilling_solid:
		var perp := Vector2.from_angle(_facing_angle + PI * 0.5)
		_vibration_offset = perp * randf_range(-VIBRATION_AMP, VIBRATION_AMP)
	else:
		_vibration_offset = _vibration_offset.lerp(Vector2.ZERO, 0.4)
	queue_redraw()


func _draw() -> void:
	var off := _vibration_offset
	# Circular body
	draw_circle(off, HALF_W, COLOR_BODY)

	# Cockpit window
	draw_circle(off + Vector2(0.0, -HALF_W * 0.4), HALF_W * 0.35, Color(0.75, 0.88, 1.0))

	# Drill tip — overlaps the circle body slightly (starts at 70% of radius).
	var tip_base := off + Vector2(0.0, HALF_W * 0.7)
	draw_colored_polygon(PackedVector2Array([
		tip_base + Vector2(0.0, DRILL_LEN),
		tip_base + Vector2( DRILL_TIP_W, 0.0),
		tip_base + Vector2(-DRILL_TIP_W, 0.0),
	]), COLOR_DRILL)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_drag_active = true
			_drag_start  = mb.position
			_thrust = Vector2.ZERO
		else:
			_drag_active = false
			_thrust = Vector2.ZERO
			velocity = Vector2.ZERO

	elif event is InputEventMouseMotion and _drag_active:
		_thrust = (event.position - _drag_start).limit_length(max_speed)
		if _thrust.length() > 0.5:
			_facing_angle = _thrust.angle()


func _physics_process(delta: float) -> void:
	# Gravity always pulls down.
	velocity.y += gravity * delta

	if _drag_active:
		velocity.x = _thrust.x
		velocity.y = _thrust.y
	else:
		velocity.x = move_toward(velocity.x, 0.0, max_speed * 4.0 * delta)

	var motion := velocity * delta

	# Resolve X axis
	var candidate_x := position + Vector2(motion.x, 0.0)
	if _overlaps_solid(candidate_x):
		velocity.x = 0.0
	else:
		position.x = candidate_x.x

	# Resolve Y axis
	var candidate_y := position + Vector2(0.0, motion.y)
	if _overlaps_solid(candidate_y):
		velocity.y = 0.0  # reset so gravity doesn't accumulate while grounded
	else:
		position.y = candidate_y.y

	# Drilling — sample several points from inside the circle to the drill tip.
	# Using a set to avoid damaging the same tile multiple times per frame.
	_is_drilling_solid = false
	if world_grid != null and _drag_active and _thrust.length() > 1.0:
		var drill_dir := Vector2.from_angle(_facing_angle)
		var damaged: Dictionary = {}
		var perp := Vector2.from_angle(_facing_angle + PI * 0.5)
		# Sample starts at 50% of the circle radius (overlaps body) and goes to the tip.
		for i in range(5):
			var t := (HALF_W * 0.5) + i * (HALF_W * 0.5 + DRILL_LEN) / 4.0
			var probe := position + drill_dir * t
			var gp := world_grid.world_to_grid(probe)
			if not damaged.has(gp):
				damaged[gp] = true
				if WorldGrid.is_solid(world_grid.get_tile(gp.x, gp.y)):
					_is_drilling_solid = true
				world_grid.damage_tile(gp.x, gp.y, drill_power * delta)
		# Lateral samples at the circle edge so the body face also drills.
		for lateral: float in [-HALF_W * 0.65, HALF_W * 0.65]:
			var probe := position + drill_dir * HALF_W + perp * lateral
			var gp := world_grid.world_to_grid(probe)
			if not damaged.has(gp):
				damaged[gp] = true
				if WorldGrid.is_solid(world_grid.get_tile(gp.x, gp.y)):
					_is_drilling_solid = true
				world_grid.damage_tile(gp.x, gp.y, drill_power * delta)


## Returns true if the circle body at `pos` overlaps any solid tile.
## Checks 8 points on the circumference (cardinal + diagonal).
func _overlaps_solid(pos: Vector2) -> bool:
	if world_grid == null:
		return false
	var r := HALF_W - _SKIN
	var d := r * 0.707  # cos/sin 45°
	var probes := [
		pos + Vector2(  0.0,   -r),
		pos + Vector2(  0.0,    r),
		pos + Vector2(   -r,  0.0),
		pos + Vector2(    r,  0.0),
		pos + Vector2(   -d,   -d),
		pos + Vector2(    d,   -d),
		pos + Vector2(   -d,    d),
		pos + Vector2(    d,    d),
	]
	for p: Vector2 in probes:
		var gp := world_grid.world_to_grid(p)
		if WorldGrid.is_solid(world_grid.get_tile(gp.x, gp.y)):
			return true
	return false
