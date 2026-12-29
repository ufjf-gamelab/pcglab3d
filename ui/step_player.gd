extends PanelContainer
class_name StepPlayer

signal step_changed(index: int)

@export var play_icon: Texture2D
@export var pause_icon: Texture2D

const COLORS := {
	UGen.Step.CUT: Color("#b98cff"),
	UGen.Step.ROOM: Color("#ff8a5c"),
	UGen.Step.CORRIDOR: Color("#4ea1ff"),
	UGen.Step.PORTALS: Color("#5fd35f"),
	UGen.Step.OBJECTS: Color("#ffc233"),
}

var steps: Array[Dictionary] = []
var current_index := -1
var locked := false

func _ready():
	%First.pressed.connect(go_to.bind(0))
	%Previous.pressed.connect(func(): go_to(current_index - 1))
	%Play.pressed.connect(toggle_play)
	%Next.pressed.connect(func(): go_to(current_index + 1))
	%Last.pressed.connect(finish)
	%Timeline.step_selected.connect(go_to)
	%StepTime.value = %Timer.wait_time
	%StepTime.value_changed.connect(func(value): %Timer.wait_time = value)
	%StepTime.get_line_edit().text_changed.connect(_on_step_time_typed)
	%Timer.timeout.connect(_on_timer_timeout)

func set_steps(new_steps: Array[Dictionary]):
	stop()
	steps = new_steps.duplicate()
	var colors: Array[Color] = []
	for step in steps:
		colors.append(COLORS[step.type])
	%Timeline.set_colors(colors)
	var used_types := steps.map(func(step): return step.type)
	for type in COLORS:
		%Legend.get_child(type).visible = type in used_types
	set_locked(false)

func set_locked(value: bool):
	locked = value
	$HBox.modulate.a = 0.4 if locked else 1.0
	%Timeline.mouse_filter = MOUSE_FILTER_IGNORE if locked else MOUSE_FILTER_STOP
	show_step(steps.size() - 1)

func is_at_end() -> bool:
	return current_index == steps.size() - 1

func go_to(index: int):
	stop()
	show_step(index)

func show_step(index: int):
	current_index = clampi(index, -1, steps.size() - 1)
	var is_at_start := current_index <= 0
	%First.disabled = locked or is_at_start
	%Previous.disabled = locked or is_at_start
	%Play.disabled = locked or steps.is_empty()
	%Next.disabled = is_at_end()
	%Last.disabled = is_at_end()
	%Timeline.set_current(current_index)
	step_changed.emit(current_index)

func toggle_play():
	if not %Timer.is_stopped():
		stop()
		return
	if is_at_end():
		show_step(0)
	%Timer.start()
	%Play.icon = pause_icon

func stop():
	%Timer.stop()
	%Play.icon = play_icon

func finish():
	if not is_at_end():
		go_to(steps.size() - 1)

func _on_timer_timeout():
	show_step(current_index + 1)
	if is_at_end():
		stop()

func _on_step_time_typed(text: String):
	var time_input: LineEdit = %StepTime.get_line_edit()
	var caret_column := time_input.caret_column
	time_input.text = text.replace(",", ".")
	time_input.caret_column = caret_column
