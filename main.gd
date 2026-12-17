extends Node

@export var pipe_scene: PackedScene = preload("res://gobtop.tscn")

const SCROLL_SPEED := 160.0  # World pixels per second.
const FIRST_PAIR_X := 740.0
const PIPE_DELAY := 100
const PIPE_RANGE := 200

var game_running: bool
var game_over: bool
var scroll := 0.0
var score := 0
var screen_size: Vector2i
var roof_y: float
var pipes: Array[Area2D] = []

@onready var score_label: Label = $HUD/ScoreLabel
@onready var ground: Area2D = $ground
@onready var strip: Sprite2D = $ground/Sprite2D
@onready var pipe_timer: Timer = $goblintimer
@onready var sky: Sprite2D = $Background
var strips: Array[Sprite2D] = []
var strip_width: float

func _ready() -> void:
	# Move the rooftop art, keeping its collision shape stationary.
	strip_width = strip.get_rect().size.x
	strips.append(strip)
	# Keep the flight height and roof at the same coordinates on every screen.
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT
	get_window().content_scale_size = Vector2i(408, 936)
	get_viewport().size_changed.connect(_layout_view)
	_layout_view()
	$santa.ceiling_hit.connect(bird_hit)
	roof_y = strip.to_global(strip.get_rect().position).y
	$ground/CollisionShape2D.hit.connect($santa.land.bind(roof_y))
	$santa.landed.connect(stop_game)
	new_game()

func new_game() -> void:
	pipe_timer.stop()
	get_tree().call_group(&"pipes", &"queue_free")
	pipes.clear()
	game_running = false
	game_over = false
	$GameOver.hide()
	$HUD/StartHint.show()
	score = 0
	_update_score()
	scroll = 0.0
	_place_ground()
	$santa.reset()
	generate_pipes()

func generate_pipes() -> void:
	var pipe := pipe_scene.instantiate() as Area2D
	screen_size = Vector2i(get_viewport().get_visible_rect().size)
	var center_y := roundi(roof_y * 0.5)
	# Keep both goblins anchored, with a few pixels of overlap at each edge.
	var spread := clampi(pipe.get_reach() - center_y - 4, 0, PIPE_RANGE)
	var spawn_x := float(screen_size.x + PIPE_DELAY)
	# Keep the distance between pairs the same on every screen.
	if not pipes.is_empty():
		spawn_x = pipes.back().position.x + SCROLL_SPEED * pipe_timer.wait_time
	pipe.position = Vector2(spawn_x, center_y + randi_range(-spread, spread))
	pipe.hit.connect(bird_hit)
	pipe.scored.connect(_on_scored, CONNECT_ONE_SHOT)
	add_child(pipe)
	move_child(pipe, ground.get_index())  # Draw behind the roofs and sleigh.
	pipes.append(pipe)

func _physics_process(delta: float) -> void:
	if not game_running:
		return
	var distance := SCROLL_SPEED * delta
	scroll = fmod(scroll + distance, strip_width * ground.scale.x)
	_place_ground()
	for pipe in pipes:
		pipe.position.x -= distance
	# Pairs are ordered from left to right. Retire the oldest once fully offscreen.
	while not pipes.is_empty() and pipes[0].position.x < -PIPE_DELAY:
		pipes.pop_front().queue_free()

func _layout_view() -> void:
	var view := get_viewport().get_visible_rect().size
	# Center the village. Mirror only the extra scenery beyond its edges.
	var tex_size := sky.texture.get_size()
	var area := (view / sky.scale).ceil() + Vector2(2, 2)
	sky.position = view * 0.5
	sky.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	sky.region_enabled = true
	var origin := ((tex_size - area) * 0.5).floor()
	# Leave room for the moon to the left of the tree in portrait mode.
	origin.x = minf(origin.x, 167.0)
	sky.region_rect = Rect2(origin, area)

	# One additional tile covers the part moving off the left edge.
	var count := ceili(view.x / (strip_width * ground.scale.x)) + 1
	while strips.size() < count:
		var tile := strip.duplicate() as Sprite2D
		ground.add_child(tile)
		strips.append(tile)
	while strips.size() > count:
		strips.pop_back().queue_free()
	_place_ground()

	# Keep the centered prompts inside narrow phone screens.
	$GameOver/Title.add_theme_font_size_override("font_size", mini(96, int(view.x / 6.4)))
	$HUD/StartHint.add_theme_font_size_override("font_size", mini(48, int(view.x / 8.0)))
	if not game_running and not game_over and not pipes.is_empty():
		pipes[0].position.x = view.x + PIPE_DELAY
	elif game_running:
		_fill_view()

func _fill_view() -> void:
	var edge := get_viewport().get_visible_rect().size.x + PIPE_DELAY
	while not pipes.is_empty() and pipes.back().position.x < edge:
		generate_pipes()

func _place_ground() -> void:
	var offset := strip_width * 0.5 - ground.position.x / ground.scale.x
	var first := offset - fposmod(offset + scroll / ground.scale.x, strip_width)
	for i in strips.size():
		strips[i].position.x = first + i * strip_width

func _input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	if game_over:
		return
	if not game_running:
		start_game()
	elif $santa.flying:
		$santa.flap()

func start_game() -> void:
	$HUD/StartHint.hide()
	game_running = true
	$santa.flying = true
	$santa.flap()
	# Give the same four-second approach even on a widescreen display.
	pipes[0].position.x = FIRST_PAIR_X
	_fill_view()
	pipe_timer.start()

func _on_goblintimer_timeout() -> void:
	if game_running:
		_fill_view()

func _on_scored() -> void:
	if game_running:
		score += 1
		_update_score()

func _update_score() -> void:
	score_label.text = "SCORE %d" % score

func bird_hit() -> void:
	if not game_running:
		return
	stop_game()
	$santa.flying = false
	$santa.falling = true
	$santa.velocity.y = maxf(0.0, $santa.velocity.y)

func stop_game() -> void:
	pipe_timer.stop()
	game_running = false
	game_over = true
	if $santa.grounded:
		$GameOver.show()
