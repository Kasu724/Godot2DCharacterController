extends RefCounted

const GROUNDED := &"grounded"
const AIRBORNE := &"airborne"
const WALL_SLIDE := &"wall_slide"
const WALL_JUMP := &"wall_jump"
const DASH := &"dash"

var player


func _init(player_node) -> void:
	player = player_node


func enter() -> void:
	pass


func handle_action(_delta: float) -> void:
	if player.can_dash and player.dash_available \
			and Input.is_action_just_pressed("dash") and not player.is_wall_sliding:
		player.change_state(DASH)


func physics_update(_delta: float) -> StringName:
	return &""


func after_move() -> void:
	pass


func surface_state() -> StringName:
	if player.is_on_floor():
		return GROUNDED
	if should_wall_slide():
		return WALL_SLIDE
	if player.wall_jump_timer > 0.0:
		return WALL_JUMP
	return AIRBORNE


func should_wall_slide() -> bool:
	return (
		player.can_wall_jump
		and not player.is_on_floor()
		and player.is_on_wall()
		and player.direction != 0.0
		and player.velocity.y > 0.0
	)


func apply_vertical_motion(delta: float) -> void:
	if not player.is_on_floor() and not player.is_wall_sliding:
		player.velocity.y += player.gravity * delta
	_try_jump()
	if player.velocity.y < 0.0:
		var multiplier: float = (
			player.variable_jump_multiplier
			if Input.is_action_pressed("jump")
			else player.low_jump_multiplier
		)
		player.velocity.y += player.gravity * (multiplier - 1.0) * delta
	elif player.velocity.y > 0.0:
		player.velocity.y += player.gravity * (player.fall_multiplier - 1.0) * delta


func apply_horizontal_motion(delta: float) -> void:
	if player.is_wall_jump_locked() or player.current_state_name == DASH:
		return
	var speed: float = player.base_speed * (0.5 if player.is_crouching else 1.0)
	var target_speed: float = player.direction * speed if player.direction != 0.0 else 0.0
	player.velocity.x = move_toward(
		player.velocity.x,
		target_speed,
		(player.acceleration if player.direction != 0.0 else player.deceleration) * delta,
	)


func _try_jump() -> void:
	if Input.is_action_just_pressed("jump") and player.has_headroom():
		player.jump_buffer_timer = player.jump_buffer_time
	if player.jump_buffer_timer <= 0.0:
		return
	if player.is_on_floor() or player.coyote_timer > 0.0:
		player.velocity.y = player.jump_velocity
		_finish_jump(AIRBORNE)
	elif player.can_wall_jump and player.is_wall_sliding:
		player.wall_jump_timer = player.wall_jump_duration
		player.velocity = Vector2(
			player.wall_jump_velocity.x
			if player.animated_sprite.flip_h
			else -player.wall_jump_velocity.x,
			player.wall_jump_velocity.y,
		)
		player.animated_sprite.flip_h = not player.animated_sprite.flip_h
		_finish_jump(WALL_JUMP)
	elif player.can_double_jump and not player.has_double_jumped:
		player.velocity.y = player.jump_velocity
		player.has_double_jumped = true
		_finish_jump(AIRBORNE)


func _finish_jump(next_state: StringName) -> void:
	player.jump_buffer_timer = 0.0
	player.coyote_timer = 0.0
	player.dash_available = true
	if player.current_state_name != DASH:
		player.change_state(next_state)
