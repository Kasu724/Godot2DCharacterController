extends "res://scripts/player/player_state.gd"


func enter() -> void:
	player.dash_timer = player.dash_duration
	player.dash_available = false
	var dash_direction: float = player.direction
	if dash_direction == 0.0:
		dash_direction = -1.0 if player.animated_sprite.flip_h else 1.0
	player.velocity.x = dash_direction * (
		player.roll_speed if player.is_crouching else player.dash_speed
	)


func handle_action(delta: float) -> void:
	player.dash_timer -= delta
	if player.direction != 0.0 and player.direction != sign(player.velocity.x):
		player.velocity.x = 0.0
		player.change_state(surface_state())
	elif player.dash_timer <= 0.0:
		player.velocity.x = move_toward(
			player.velocity.x,
			0.0,
			player.deceleration * delta,
		)
		player.change_state(surface_state())


func physics_update(delta: float) -> StringName:
	player.is_wall_sliding = should_wall_slide()
	if player.is_wall_sliding:
		player.velocity.y = player.wall_slide_speed
	apply_vertical_motion(delta)
	return &""
