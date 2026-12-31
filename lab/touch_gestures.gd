extends Node
class_name TouchGestures

enum State { IDLE, WAITING, TAP, DRAWING, CAMERA }
enum Gesture { NONE, MOVE, ZOOM, ROTATE }

const DRAG_DISTANCE := 12.0
const MIN_FINGER_MOVE := 2.0
const GESTURE_START_DISTANCE := 24.0
const SMOOTHNESS := 15.0
const MOUSE_RETURN_TIME := 500

@export var view: Node3D

var state := State.IDLE
var using_touch := false
var one_finger_draws := false
var position := Vector2.ZERO
var last_touch_time := 0

var fingers := {}
var smooth_fingers := {}
var gesture := Gesture.NONE
var start_line := Vector2.ZERO
var start_center := Vector2.ZERO
var had_two_fingers := false

func _process(delta):
	match state:
		State.TAP:
			state = State.IDLE
		State.DRAWING:
			position = fingers.values()[0]
		State.CAMERA:
			move_camera(delta)

func is_pressing() -> bool:
	return state in [State.TAP, State.DRAWING]

func _input(event):
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		using_touch = true
		last_touch_time = Time.get_ticks_msec()
		if fingers.is_empty():
			position = event.position
	elif event is InputEventMouse and is_real_mouse(event):
		using_touch = false

func _unhandled_input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			press_finger(event)
		else:
			release_finger(event)
	elif event is InputEventScreenDrag:
		drag_finger(event)

func is_real_mouse(event: InputEventMouse) -> bool:
	if event.device == InputEvent.DEVICE_ID_EMULATION or not fingers.is_empty():
		return false
	if event is InputEventMouseMotion and event.relative == Vector2.ZERO:
		return false
	return Time.get_ticks_msec() - last_touch_time > MOUSE_RETURN_TIME

func press_finger(event: InputEventScreenTouch):
	if not view.active or view.input_locked:
		return
	fingers[event.index] = event.position
	smooth_fingers[event.index] = event.position
	if fingers.size() == 1:
		state = State.WAITING
		had_two_fingers = false
		gesture = Gesture.NONE
	elif state == State.WAITING:
		state = State.CAMERA
	start_two_finger_gesture()

func release_finger(event: InputEventScreenTouch):
	if not fingers.has(event.index):
		return
	if state == State.DRAWING and event.index == fingers.keys()[0]:
		position = event.position
		state = State.CAMERA
	fingers.erase(event.index)
	smooth_fingers.erase(event.index)
	if fingers.is_empty():
		state = State.TAP if state == State.WAITING and not event.canceled else State.IDLE
	start_two_finger_gesture()

func drag_finger(event: InputEventScreenDrag):
	if not fingers.has(event.index):
		return
	if state == State.WAITING:
		if event.position.distance_to(position) < DRAG_DISTANCE:
			return
		state = State.DRAWING if one_finger_draws else State.CAMERA
	if event.position.distance_to(fingers[event.index]) >= MIN_FINGER_MOVE:
		fingers[event.index] = event.position

func start_two_finger_gesture():
	if smooth_fingers.size() >= 2:
		had_two_fingers = true
		start_line = finger_line(smooth_fingers.values())
		start_center = finger_center(smooth_fingers.values())

func finger_line(positions: Array) -> Vector2:
	return positions[1] - positions[0]

func finger_center(positions: Array) -> Vector2:
	return (positions[0] + positions[1]) / 2

func move_camera(delta: float):
	var from := smooth_fingers.values()
	for index in fingers:
		smooth_fingers[index] = smooth_fingers[index].lerp(fingers[index], minf(delta * SMOOTHNESS, 1.0))
	var to := smooth_fingers.values()
	if to.size() == 1:
		if not had_two_fingers:
			view.drag_ground(from[0], to[0], 1.0, 0.0)
		return

	var old_line := finger_line(from)
	var new_line := finger_line(to)
	match gesture:
		Gesture.NONE:
			gesture = find_gesture(to)
		Gesture.MOVE:
			view.drag_ground(finger_center(from), finger_center(to), 1.0, 0.0)
		Gesture.ZOOM:
			view.drag_ground(start_center, start_center, old_line.length() / maxf(new_line.length(), 1.0), 0.0)
		Gesture.ROTATE:
			view.drag_ground(start_center, start_center, 1.0, old_line.angle_to(new_line))

func find_gesture(positions: Array) -> Gesture:
	var line := finger_line(positions)
	var move_distance := finger_center(positions).distance_to(start_center)
	var zoom_distance := absf(line.length() - start_line.length())
	var turn_distance := absf(start_line.angle_to(line)) * start_line.length()
	var longest := maxf(move_distance, maxf(zoom_distance, turn_distance))
	if longest < GESTURE_START_DISTANCE:
		return Gesture.NONE
	if longest == zoom_distance:
		return Gesture.ZOOM
	if longest == turn_distance:
		return Gesture.ROTATE
	return Gesture.MOVE
