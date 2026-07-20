extends CharacterBody2D

const PlayerState = preload("res://scripts/player/player_state.gd")
const GroundedState = preload("res://scripts/player/states/grounded_state.gd")
const AirborneState = preload("res://scripts/player/states/airborne_state.gd")
const WallSlideState = preload("res://scripts/player/states/wall_slide_state.gd")
const WallJumpState = preload("res://scripts/player/states/wall_jump_state.gd")
const DashState = preload("res://scripts/player/states/dash_state.gd")

@export_category("Player Movement")

@export_group("Abilities")
@export var can_crouch := true
@export var can_dash := true
@export var can_double_jump := true
@export var can_wall_jump := true

@export_group("Horizontal")
@export var base_speed := 225.0
@export var acceleration := 1500.0
@export var deceleration := 2000.0

@export_group("Vertical")
@export var jump_velocity := -500.0
@export var variable_jump_multiplier := 1.75
@export var fall_multiplier := 1.0
@export var low_jump_multiplier := 3.5
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.15

@export_group("Wall")
@export var wall_jump_velocity := Vector2(180.0, -400.0)
@export var wall_slide_speed := 50.0
@export var wall_jump_duration := 0.15

@export_group("Other")
@export var dash_speed := 500.0
@export var dash_duration := 0.15
@export var roll_speed := 300.0
@export var land_time := 0.2
@export var crouching_position := Vector2(0.0, 7.0)
@export var push_force := 80.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var crouch_ray_left: RayCast2D = $"RayCast2D 1"
@onready var crouch_ray_right: RayCast2D = $"RayCast2D 2"

var direction := 0.0
# Context that can overlap the exclusive movement state.
var is_crouching := false
var is_wall_sliding := false
var has_double_jumped := false
var dash_available := true
var is_landing := false

var dash_timer := 0.0
var wall_jump_timer := 0.0
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var landing_timer := 0.0

var current_state: PlayerState
var current_state_name: StringName

var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
var standing_shape: RectangleShape2D
var crouching_shape := RectangleShape2D.new()
var standing_position: Vector2
var was_on_floor := false

var _states: Dictionary[StringName, PlayerState]


func _ready() -> void:
	_initialize_shapes()
	_states = {
		PlayerState.GROUNDED: GroundedState.new(self),
		PlayerState.AIRBORNE: AirborneState.new(self),
		PlayerState.WALL_SLIDE: WallSlideState.new(self),
		PlayerState.WALL_JUMP: WallJumpState.new(self),
		PlayerState.DASH: DashState.new(self),
	}
	change_state(PlayerState.GROUNDED if is_on_floor() else PlayerState.AIRBORNE)


func _physics_process(delta: float) -> void:
	was_on_floor = is_on_floor()
	_update_input_direction()
	_update_crouch()
	current_state.handle_action(delta)
	_update_timers(delta)
	_update_state_physics(delta)

	move_and_slide()
	_push_rigid_bodies()
	_detect_landing()
	current_state.after_move()
	_play_animation()


func change_state(state_name: StringName) -> void:
	var next_state: PlayerState = _states.get(state_name)
	assert(next_state != null, "Unknown player state: %s" % state_name)
	if current_state == next_state:
		return
	current_state = next_state
	current_state_name = state_name
	current_state.enter()


func _initialize_shapes() -> void:
	standing_shape = collision_shape.shape.duplicate() as RectangleShape2D
	assert(standing_shape != null, "Player crouching requires a RectangleShape2D")
	crouching_shape.size = Vector2(standing_shape.size.x, standing_shape.size.y * 0.5)
	standing_position = collision_shape.position


func _update_input_direction() -> void:
	if is_wall_jump_locked() and current_state_name != PlayerState.DASH:
		return
	direction = Input.get_axis("move_left", "move_right")
	if direction != 0.0 and not is_wall_sliding:
		animated_sprite.flip_h = direction < 0.0


func _update_crouch() -> void:
	if can_crouch and Input.is_action_pressed("crouch") and is_on_floor():
		is_crouching = true
		collision_shape.shape = crouching_shape
		collision_shape.position = crouching_position
	elif has_headroom():
		is_crouching = false
		collision_shape.shape = standing_shape
		collision_shape.position = standing_position


func has_headroom() -> bool:
	return not crouch_ray_left.is_colliding() and not crouch_ray_right.is_colliding()


func is_wall_jump_locked() -> bool:
	return wall_jump_timer > 0.0 or current_state_name == PlayerState.WALL_JUMP


func _update_state_physics(delta: float) -> void:
	for _transition in 4:
		var next_state := current_state.physics_update(delta)
		if next_state == &"":
			return
		change_state(next_state)
	push_error("Player state exceeded the per-frame transition limit")


func _update_timers(delta: float) -> void:
	if wall_jump_timer > 0.0:
		wall_jump_timer = maxf(wall_jump_timer - delta, 0.0)
	if is_on_floor():
		coyote_timer = coyote_time
		has_double_jumped = false
		dash_available = true
	else:
		coyote_timer -= delta
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta
	if is_landing:
		landing_timer -= delta
		if landing_timer <= 0.0:
			is_landing = false


func _push_rigid_bodies() -> void:
	for index in get_slide_collision_count():
		var collision := get_slide_collision(index)
		var body := collision.get_collider() as RigidBody2D
		if body:
			body.apply_central_impulse(-collision.get_normal() * push_force)


func _detect_landing() -> void:
	if was_on_floor != is_on_floor() and is_on_floor():
		is_landing = true
		landing_timer = land_time


func _play_animation() -> void:
	if current_state_name == PlayerState.DASH:
		animated_sprite.play(&"roll" if is_crouching else &"dash")
	elif is_landing and not is_crouching and direction == 0.0:
		animated_sprite.play(&"land")
	elif is_on_floor():
		if direction == 0.0:
			animated_sprite.play(&"crouch" if is_crouching else &"idle")
		else:
			animated_sprite.play(&"crouch walk" if is_crouching else &"run")
	elif is_wall_sliding:
		animated_sprite.play(&"wall slide")
	elif velocity.y <= 0.0:
		animated_sprite.play(&"jump rise")
		if animated_sprite.frame == 3:
			animated_sprite.pause()
	else:
		animated_sprite.play(&"jump fall")
		if animated_sprite.frame == 1:
			animated_sprite.pause()
