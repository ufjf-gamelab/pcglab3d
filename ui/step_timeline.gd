extends Control
class_name StepTimeline

signal step_selected(index: int)

@export var color_gap := 2.0
@export var bar_height := 10.0
@export var idle_alpha := 0.35

var step_colors: Array[Color] = []
var current_index := -1

func set_colors(new_colors: Array[Color]):
	step_colors = new_colors
	queue_redraw()

func set_current(index: int):
	current_index = index
	queue_redraw()

func _draw():
	var last_index := step_colors.size() - 1
	var is_replaying := current_index < last_index
	for index in step_colors.size():
		var color := step_colors[index]
		var bar := Rect2(index * step_width(), (size.y - bar_height) / 2, step_width(), bar_height)
		if index < last_index and step_colors[index + 1] != color:
			bar.size.x -= color_gap
		var already_shown := is_replaying and index <= current_index
		if not already_shown:
			color.a = idle_alpha
		draw_rect(bar, color)

func _gui_input(event: InputEvent):
	if step_colors.is_empty():
		return
	var is_click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var is_drag: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT
	if is_click or is_drag:
		var clicked_index := int(event.position.x / step_width())
		step_selected.emit(clampi(clicked_index, 0, step_colors.size() - 1))

func step_width() -> float:
	return size.x / step_colors.size()
