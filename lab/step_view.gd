extends MeshInstance3D
class_name StepView

@export var dresser: DungeonDresser
@export var cut_height := 1.02
@export var highlight_height := 0.08
@export var highlight_alpha := 0.55

func show_step(steps: Array[Dictionary], current_index: int):
	mesh = null
	if current_index >= steps.size() - 1:
		dresser.show_all()
		return

	var visible_cells := {}
	var visible_entities := {}
	var cut_lines := []
	for step in steps.slice(0, current_index + 1):
		match step.type:
			UGen.Step.CUT:
				cut_lines.append(step.cells)
			UGen.Step.ROOM, UGen.Step.CORRIDOR:
				add_cells(visible_cells, step.cells)
			_:
				add_cells(visible_entities, step.cells)
	dresser.show_only(visible_cells, visible_entities)

	var current_step := steps[current_index]
	var drawing := ImmediateMesh.new()
	if not cut_lines.is_empty():
		draw_cuts(drawing, cut_lines, visible_cells)
	if current_step.type != UGen.Step.CUT:
		draw_highlight(drawing, current_step)
	mesh = drawing

func add_cells(target: Dictionary, cells: Array):
	for cell in cells:
		target[Vector2i(cell.x, cell.z)] = true

func draw_cuts(drawing: ImmediateMesh, cut_lines: Array, visible_cells: Dictionary):
	var map_size: int = UGen.MAP_SIZE
	var top_left := Vector3i.ZERO
	var top_right := Vector3i(map_size, 0, 0)
	var bottom_left := Vector3i(0, 0, map_size)
	var bottom_right := Vector3i(map_size, 0, map_size)
	var map_border := [
		[top_left, top_right],
		[top_left, bottom_left],
		[top_right, bottom_right],
		[bottom_left, bottom_right],
	]

	drawing.surface_begin(Mesh.PRIMITIVE_LINES)
	drawing.surface_set_color(StepPlayer.COLORS[UGen.Step.CUT])
	for line in map_border + cut_lines:
		draw_cut_line(drawing, line[0], line[1], visible_cells)
	drawing.surface_end()

func draw_cut_line(drawing: ImmediateMesh, line_start: Vector3i, line_end: Vector3i, visible_cells: Dictionary):
	var direction := (line_end - line_start).sign()
	var side_offset := Vector2i(direction.z, direction.x)
	var point := line_start
	while point != line_end:
		var next_point := point + direction
		var cell := Vector2i(point.x, point.z)
		var opposite_cell := cell - side_offset
		if not visible_cells.has(cell) and not visible_cells.has(opposite_cell):
			drawing.surface_add_vertex(cut_vertex(point))
			drawing.surface_add_vertex(cut_vertex(next_point))
		point = next_point

func cut_vertex(point: Vector3i) -> Vector3:
	return Vector3(point.x - 0.5, cut_height, point.z - 0.5)

func draw_highlight(drawing: ImmediateMesh, step: Dictionary):
	drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	drawing.surface_set_color(Color(StepPlayer.COLORS[step.type], highlight_alpha))
	for cell: Vector3i in step.cells:
		var top_left := Vector3(cell.x - 0.5, highlight_height, cell.z - 0.5)
		var top_right := top_left + Vector3(1, 0, 0)
		var bottom_left := top_left + Vector3(0, 0, 1)
		var bottom_right := top_left + Vector3(1, 0, 1)
		for vertex in [top_left, top_right, bottom_right, top_left, bottom_right, bottom_left]:
			drawing.surface_add_vertex(vertex)
	drawing.surface_end()
