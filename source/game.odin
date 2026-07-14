package game

import rl "vendor:raylib/v55"

run: bool

player_pos: rl.Vector2
player_vel: rl.Vector2
player_grounded: bool

init :: proc() {
	run = true

	rl.SetConfigFlags({.VSYNC_HINT})
	rl.InitWindow(1280, 720, "My Odin Raylib Game")

	player_pos = {640, 320}
	player_vel = {}
	player_grounded = true
}

update :: proc() {
	dt := rl.GetFrameTime()

	if rl.IsKeyDown(.LEFT) {
		player_vel.x = -400
	} else if rl.IsKeyDown(.RIGHT) {
		player_vel.x = 400
	} else {
		player_vel.x = 0
	}

	player_vel.y += 2000 * dt

	if player_grounded && rl.IsKeyPressed(.SPACE) {
		player_vel.y = -600
		player_grounded = false
	}

	player_pos += player_vel * dt

	ground_y := f32(rl.GetScreenHeight()) - 64

	if player_pos.y > ground_y {
		player_pos.y = ground_y
		player_vel.y = 0
		player_grounded = true
	}

	rl.BeginDrawing()
	rl.ClearBackground(rl.BLUE)

	rl.DrawRectangleV(
		player_pos,
		{64, 64},
		rl.GREEN,
	)

	rl.EndDrawing()

	free_all(context.temp_allocator)
}

should_run :: proc() -> bool {
	when ODIN_OS != .JS {
		if rl.WindowShouldClose() {
			run = false
		}
	}

	return run
}

shutdown :: proc() {
	rl.CloseWindow()
}

parent_window_size_changed :: proc(w, h: int) {
	// Keep the fixed 1280x720 game resolution for now.
}
