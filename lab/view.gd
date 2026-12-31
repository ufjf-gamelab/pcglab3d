extends Node3D

var camera_position:Vector3
var camera_rotation:Vector3

var zoom:float = 30.0 # 30 = Standard zoom level, in meters

var active := true

# Visão inicial do jogo
@export var home_position := Vector3(20, 0, 20)
@export var home_rotation := Vector3(-35, 0, 0)
@export var home_zoom := 120.0
@export var min_zoom := 15.0
@export var max_zoom := 200.0
@export var zoom_step := 10.0
@export var move_speed := 40.0
@export var screen_offset := Vector2(110, 56)

# Bloqueia só o controle do jogador
var input_locked := false

@onready var camera = $EditCamera

func _ready():
	# Começa na visão inicial
	camera_position = home_position
	camera_rotation = home_rotation
	zoom = home_zoom
	position = home_position
	rotation_degrees = home_rotation
	camera.position = Vector3(0, 0, zoom)

func fit_map():
	var old_home_position := home_position
	var old_home_zoom := home_zoom
	var map_center: float = UGen.MAP_SIZE / 2.0
	home_position = Vector3(map_center, 0, map_center)
	home_zoom = minf(UGen.MAP_SIZE * 3.0, max_zoom)
	camera_position *= home_position.x / old_home_position.x
	zoom = clampf(zoom * home_zoom / old_home_zoom, min_zoom, max_zoom)
	position = camera_position
	camera.position = Vector3(0, 0, zoom)
	apply_screen_offset()

func apply_screen_offset():
	var screen_height := get_viewport().get_visible_rect().size.y
	var visible_meters: float = camera.position.z * tan(deg_to_rad(camera.fov / 2)) * 2
	var meters_per_pixel := visible_meters / screen_height
	camera.h_offset = screen_offset.x * meters_per_pixel
	camera.v_offset = -screen_offset.y * meters_per_pixel

func change_zoom(amount: float):
	zoom = clampf(zoom + amount, min_zoom, max_zoom)

# Leva a câmera de volta à visão inicial, interpolando
func go_home():
	camera_position = home_position
	var delta_y := wrapf(home_rotation.y - rotation_degrees.y, -180.0, 180.0)
	camera_rotation = Vector3(home_rotation.x, rotation_degrees.y + delta_y, home_rotation.z)
	zoom = home_zoom

func _process(delta):
	if not active:
		return
	
	# Set position and rotation to targets
	
	position = position.lerp(camera_position, minf(delta * 8, 1.0))
	rotation_degrees = rotation_degrees.lerp(camera_rotation, minf(delta * 6, 1.0))
	
	# Smoothly update zoom
	
	camera.position = camera.position.lerp(Vector3(0, 0, zoom), minf(delta * 8, 1.0))
	apply_screen_offset()
	
	handle_input(delta)

# Handle input

func handle_input(delta):
	
	if not active or input_locked:
		return
	
	# Rotation
	
	var input := Vector3.ZERO
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	
	if not typing:
		input.x = Input.get_axis("move_left", "move_right")
		input.z = Input.get_axis("move_forward", "move_back")
	
	input = input.rotated(Vector3.UP, rotation.y).normalized()
	
	camera_position = keep_inside_map(camera_position + input * move_speed * delta)
	
	# Zoom in/out
	
	var can_zoom := not Input.is_key_pressed(KEY_SHIFT) and not mouse_over_ui()
	if can_zoom and Input.is_action_just_released("zoom_in"):
		change_zoom(-zoom_step)
	if can_zoom and Input.is_action_just_released("zoom_out"):
		change_zoom(zoom_step)
	
	# Back to center
	
	if Input.is_action_pressed("camera_center") and not typing:
		go_home()

func drag_ground(from: Vector2, to: Vector2, zoom_factor: float, angle: float):
	var grabbed_point := ground_point(from)
	zoom = clampf(camera.position.z * zoom_factor, min_zoom, max_zoom)
	camera.position = Vector3(0, 0, zoom)
	rotation.y += angle
	camera_rotation = rotation_degrees
	apply_screen_offset()
	camera_position = keep_inside_map(position + grabbed_point - ground_point(to))
	position = camera_position

func ground_point(screen_position: Vector2) -> Vector3:
	var ground := Plane(Vector3.UP, Vector3.ZERO)
	return ground.intersects_ray(camera.project_ray_origin(screen_position), camera.project_ray_normal(screen_position))

func keep_inside_map(target: Vector3) -> Vector3:
	target.x = clampf(target.x, UGen.BUILD_AREA.position.x, UGen.BUILD_AREA.end.x)
	target.z = clampf(target.z, UGen.BUILD_AREA.position.y, UGen.BUILD_AREA.end.y)
	return target

func mouse_over_ui() -> bool:
	var mouse := get_viewport().get_mouse_position()
	for control: Control in get_tree().get_nodes_in_group("blocking_ui"):
		if control.is_visible_in_tree() and control.get_global_rect().has_point(mouse):
			return true
	return false

func _input(event):
	
	if not active:
		return
	
	if input_locked:
		return
	
	# Rotate camera using mouse (hold 'middle' mouse button)
	
	if event is InputEventMouseMotion:
		if Input.is_action_pressed("camera_rotate"):
			camera_rotation += Vector3(0, -event.relative.x / 10, 0)
			camera_rotation.x = clampf(camera_rotation.x - event.relative.y / 10, -89, -15)
