package game

import rl "vendor:raylib/v55"

run: bool

// ---- Pane / split model ----------------------------------------------
// A simple binary split-tree, like tmux panes.
// Each node is either a Leaf (a pane you draw into) or a Split
// (holds two children divided by a draggable divider).

Split_Dir :: enum {
	Horizontal, // divider runs vertical, panes side by side (like tmux 'C-b %')
	Vertical,   // divider runs horizontal, panes stacked (like tmux 'C-b "')
}

Pane :: struct {
	id:    int,
	title: string,
	color: rl.Color,
}

Node_Kind :: enum { Leaf, Split }

Node :: struct {
	kind:     Node_Kind,
	// Leaf data
	pane:     Pane,
	// Split data
	dir:      Split_Dir,
	ratio:    f32,      // 0..1, how much space child[0] gets
	child:    [2]^Node,
}

root: ^Node
dragging: ^Node // the split node currently being dragged, or nil

DIVIDER_THICKNESS :: f32(6)
TITLE_BAR_HEIGHT :: f32(24)

// ---- Setup -------------------------------------------------------------

init :: proc() {
	run = true
	rl.SetConfigFlags({.VSYNC_HINT, .WINDOW_RESIZABLE})
	rl.InitWindow(1280, 720, "My Odin Raylib Game")
	monitor := rl.GetCurrentMonitor()
    mw := rl.GetMonitorWidth(monitor)
    mh := rl.GetMonitorHeight(monitor)
    rl.SetWindowSize(mw, mh)
    rl.SetWindowPosition(0, 0)

	// Build an example layout: left pane, right side split top/bottom.
	left := new(Node)
	left^ = Node{kind = .Leaf, pane = Pane{0, "watchlist", rl.Color{35, 30, 45, 255}}}

	right := new(Node)
	right^ = Node{kind = .Leaf, pane = Pane{1, "logs", rl.Color{25, 40, 35, 255}}}

	root = new(Node)
	root^ = Node{
		kind  = .Split,
		dir   = .Horizontal,
		ratio = 0.75,
		child = {left, right},
	}
}

// ---- Layout math ---------------------------------------------------------
// Returns the rect for a divider within a given split, given the parent rect.

divider_rect :: proc(n: ^Node, rect: rl.Rectangle) -> rl.Rectangle {
	if n.dir == .Horizontal {
		x := rect.x + rect.width * n.ratio - DIVIDER_THICKNESS * 0.5
		return {x, rect.y, DIVIDER_THICKNESS, rect.height}
	}
	y := rect.y + rect.height * n.ratio - DIVIDER_THICKNESS * 0.5
	return {rect.x, y, rect.width, DIVIDER_THICKNESS}
}

split_children_rects :: proc(n: ^Node, rect: rl.Rectangle) -> (rl.Rectangle, rl.Rectangle) {
	if n.dir == .Horizontal {
		w0 := rect.width * n.ratio - DIVIDER_THICKNESS * 0.5
		w1 := rect.width - w0 - DIVIDER_THICKNESS
		r0 := rl.Rectangle{rect.x, rect.y, w0, rect.height}
		r1 := rl.Rectangle{rect.x + w0 + DIVIDER_THICKNESS, rect.y, w1, rect.height}
		return r0, r1
	}
	h0 := rect.height * n.ratio - DIVIDER_THICKNESS * 0.5
	h1 := rect.height - h0 - DIVIDER_THICKNESS
	r0 := rl.Rectangle{rect.x, rect.y, rect.width, h0}
	r1 := rl.Rectangle{rect.x, rect.y + h0 + DIVIDER_THICKNESS, rect.width, h1}
	return r0, r1
}

// ---- Drag handling ---------------------------------------------------
// Walk the tree, find whichever divider the mouse is over / dragging,
// update ratios on drag.

handle_drag :: proc(n: ^Node, rect: rl.Rectangle, mouse: rl.Vector2, pressed, down, released: bool) {
	if n.kind != .Split do return

	r0, r1 := split_children_rects(n, rect)
	div := divider_rect(n, rect)

	if dragging == n {
		if n.dir == .Horizontal {
			n.ratio = clamp((mouse.x - rect.x) / rect.width, 0.08, 0.92)
		} else {
			n.ratio = clamp((mouse.y - rect.y) / rect.height, 0.08, 0.92)
		}
		if released do dragging = nil
	} else if dragging == nil && pressed && rl.CheckCollisionPointRec(mouse, div) {
		dragging = n
	}

	// Recurse into children regardless (nested splits get their own dividers)
	handle_drag(n.child[0], r0, mouse, pressed, down, released)
	handle_drag(n.child[1], r1, mouse, pressed, down, released)
}

// ---- Drawing -----------------------------------------------------------

draw_node :: proc(n: ^Node, rect: rl.Rectangle) {
	if n.kind == .Leaf {
		draw_pane(n.pane, rect)
		return
	}

	r0, r1 := split_children_rects(n, rect)
	draw_node(n.child[0], r0)
	draw_node(n.child[1], r1)

	div := divider_rect(n, rect)
	hovered := rl.CheckCollisionPointRec(rl.GetMousePosition(), div)
	col := rl.Color{60, 60, 70, 255}
	if dragging == n {
		col = rl.Color{90, 140, 220, 255}
	} else if hovered {
		col = rl.Color{80, 90, 110, 255}
	}
	rl.DrawRectangleRec(div, col)
}

draw_pane :: proc(p: Pane, rect: rl.Rectangle) {
	rl.DrawRectangleRec(rect, p.color)

	// tmux-style title bar
	title_rect := rl.Rectangle{rect.x, rect.y, rect.width, TITLE_BAR_HEIGHT}
	rl.DrawRectangleRec(title_rect, rl.Color{15, 15, 20, 255})
	rl.DrawText(rl.TextFormat("%s", p.title), i32(rect.x + 8), i32(rect.y + 4), 16, rl.GREEN)

	// pane border
	rl.DrawRectangleLinesEx(rect, 1, rl.Color{70, 70, 80, 255})
}

// ---- Main loop hooks -----------------------------------------------------

update :: proc() {
	screen_rect := rl.Rectangle{0, 0, f32(rl.GetScreenWidth()), f32(rl.GetScreenHeight())}
	mouse := rl.GetMousePosition()
	pressed := rl.IsMouseButtonPressed(.LEFT)
	down := rl.IsMouseButtonDown(.LEFT)
	released := rl.IsMouseButtonReleased(.LEFT)

	handle_drag(root, screen_rect, mouse, pressed, down, released)

	rl.BeginDrawing()
	rl.ClearBackground(rl.BLACK)
	draw_node(root, screen_rect)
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
	// Layout is ratio-based (0..1), so it just adapts automatically
	// next frame since draw_node/handle_drag re-derive rects from
	// the current screen size. Nothing to do here.
}
