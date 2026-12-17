extends CharacterBody2D

signal landed
signal ceiling_hit

# A tap rises 75 pixels, then returns to the same height in one second.
const GRAVITY := 600.0
const MAX_VEL := 400.0
const FLAP_SPEED := -300.0
const START_POS := Vector2(100, 400)
const UP_ANGLE := -25.0
const DIVE_ANGLE := 62.0

var flying := false
var falling := false
var grounded := false
var idle_time := 0.0

@onready var hitbox: CollisionShape2D = $CollisionShape2D
@onready var sprite: AnimatedSprite2D = $AnimatedSprite

func _ready() -> void:
	reset()

func reset() -> void:
	flying = false
	falling = false
	grounded = false
	idle_time = 0.0
	velocity = Vector2.ZERO
	position = START_POS
	# The three PNGs are already tilted. Rotate just the level one.
	sprite.stop()
	sprite.frame = 0
	sprite.rotation = 0.0
	sprite.position.y = 0.0
	reset_physics_interpolation()

func flap() -> void:
	if flying and not falling and not grounded:
		# Replace the vertical speed so quick taps never stack impulses.
		velocity.y = FLAP_SPEED

func _physics_process(delta: float) -> void:
	if grounded:
		return
	if not flying and not falling:
		idle_time += delta
		sprite.position.y = 4.0 * sin(idle_time * TAU / 1.6)
		return

	# Integrate with the average speed over this tick.
	var old_speed := velocity.y
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_VEL)
	move_and_collide(Vector2.DOWN * (old_speed + velocity.y) * 0.5 * delta)

	# The capsule lies horizontally, so its radius is the vertical clearance.
	var radius := (hitbox.shape as CapsuleShape2D).radius
	if flying and position.y <= radius:
		position.y = radius
		ceiling_hit.emit()
	_update_pitch(delta)

	# The rooftop normally signals first. Keep a floor for standalone tests.
	if position.y >= get_viewport_rect().size.y - radius:
		land(get_viewport_rect().size.y)

func land(surface_y: float) -> void:
	if grounded or not (flying or falling):
		return
	# Area notifications arrive after motion. Settle on the roof without sinking.
	position.y = surface_y - (hitbox.shape as CapsuleShape2D).radius
	velocity = Vector2.ZERO
	flying = false
	falling = false
	grounded = true
	landed.emit()

func _update_pitch(delta: float) -> void:
	# Only the artwork tilts. The collision shape stays steady.
	sprite.position.y = move_toward(sprite.position.y, 0.0, 48.0 * delta)
	var lift := 1.0 - smoothstep(-170.0, -24.0, velocity.y)
	var dive := smoothstep(82.0, MAX_VEL, velocity.y)
	var target := UP_ANGLE * lift + DIVE_ANGLE * dive
	if falling:
		target = DIVE_ANGLE
	var eased := lerpf(sprite.rotation_degrees, target, 1.0 - exp(-11.0 * delta))
	sprite.rotation_degrees = move_toward(sprite.rotation_degrees, eased, 330.0 * delta)
