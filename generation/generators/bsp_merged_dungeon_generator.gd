extends "res://generation/generators/bsp_dungeon_generator.gd"

const TRACE_ATTEMPTS := 50

func create_corridor(first_rooms: Array[Rect2i], second_rooms: Array[Rect2i], _vertical: bool):
	var straight_corridor: Array[Rect2i] = []
	var curved_corridor: Array[Rect2i] = []
	for attempt in TRACE_ATTEMPTS:
		var start := random_point(first_rooms.pick_random())
		var end := random_point(second_rooms.pick_random())
		var corridor := trace_corridor(start, end)
		if scrapes_any_room(corridor):
			continue
		if not has_curve_outside_rooms(corridor):
			straight_corridor = corridor
			continue
		curved_corridor = corridor
		if crosses_other_corridor(corridor):
			break

	if not curved_corridor.is_empty():
		add_corridor(curved_corridor)
	elif not straight_corridor.is_empty():
		add_corridor(straight_corridor)

func add_corridor(corridor: Array):
	corridors.append(corridor)
	UGen.add_step(UGen.Step.CORRIDOR, cells_outside_rooms(corridor))

func has_curve_outside_rooms(corridor: Array[Rect2i]) -> bool:
	return is_outside_rooms(corridor[0].intersection(corridor[1]))

func crosses_other_corridor(corridor: Array[Rect2i]) -> bool:
	for other in corridors:
		for other_part in other:
			for part in corridor:
				var crossing := part.intersection(other_part)
				if crossing.has_area() and is_outside_rooms(crossing):
					return true
	return false

func is_outside_rooms(area: Rect2i) -> bool:
	return not rect_rooms.any(func(room): return room.intersects(area))

func random_point(room: Rect2i) -> Vector2i:
	var x := randi_range(room.position.x + 1, room.end.x - 2)
	var y := randi_range(room.position.y + 1, room.end.y - 2)
	return Vector2i(x, y)

func trace_corridor(start: Vector2i, end: Vector2i) -> Array[Rect2i]:
	var corner := Vector2i(end.x, start.y)
	if randf() < 0.5:
		corner = Vector2i(start.x, end.y)
		return [corridor_line(corner, end), corridor_line(start, corner)]
	return [corridor_line(start, corner), corridor_line(corner, end)]

func corridor_line(start: Vector2i, end: Vector2i) -> Rect2i:
	var half := int(corridor_width / 2.0)
	var top_left := start.min(end) - Vector2i(half, half)
	var length := (end - start).abs()
	return Rect2i(top_left, length + Vector2i(corridor_width, corridor_width))

func scrapes_any_room(corridor: Array[Rect2i]) -> bool:
	var horizontal := corridor[0]
	var vertical := corridor[1]
	for room in rect_rooms:
		var room_with_walls := room.grow(1)
		var fits_in_height := horizontal.position.y >= room.position.y and horizontal.end.y < room.end.y
		if horizontal.intersects(room_with_walls) and not fits_in_height:
			return true
		var fits_in_width := vertical.position.x >= room.position.x and vertical.end.x < room.end.x
		if vertical.intersects(room_with_walls) and not fits_in_width:
			return true
	return false

func cells_outside_rooms(corridor: Array) -> Array:
	return UGen.rects_to_cells(corridor).filter(func(cell): return not belongs_to_room(cell))

func belongs_to_room(cell: Vector3i) -> bool:
	return rect_rooms.any(func(room): return room.has_point(Vector2i(cell.x, cell.z)))

func add_corridors(gridmap: GridMap):
	var corridor_cells := {}
	for corridor in corridors:
		for cell in cells_outside_rooms(corridor):
			corridor_cells[cell] = true
			gridmap.set_cell_item(cell, UGen.FLOOR_ID)

	while not corridor_cells.is_empty():
		UGen.rooms.append(take_connected_cells(corridor_cells))

	for corridor in corridors:
		for room in rect_rooms:
			open_horizontal(corridor[0], room)
			open_vertical(corridor[1], room)

func take_connected_cells(cells: Dictionary) -> Array[Vector3i]:
	var first_cell: Vector3i = cells.keys()[0]
	var connected: Array[Vector3i] = [first_cell]
	cells.erase(first_cell)
	var index := 0
	while index < connected.size():
		for side in UGen.ROOM_SIDES:
			var neighbor := connected[index] + side
			if cells.has(neighbor):
				cells.erase(neighbor)
				connected.append(neighbor)
		index += 1
	return connected

func open_horizontal(horizontal: Rect2i, room: Rect2i):
	if not horizontal.intersects(room):
		return
	var y := horizontal.position.y + int(corridor_width / 2.0)
	if horizontal.position.x < room.position.x:
		open_passage(Vector3i(room.position.x, 0, y), Vector3i(room.position.x - 1, 0, y))
	if horizontal.end.x > room.end.x:
		open_passage(Vector3i(room.end.x - 1, 0, y), Vector3i(room.end.x, 0, y))

func open_vertical(vertical: Rect2i, room: Rect2i):
	if not vertical.intersects(room):
		return
	var x := vertical.position.x + int(corridor_width / 2.0)
	if vertical.position.y < room.position.y:
		open_passage(Vector3i(x, 0, room.position.y), Vector3i(x, 0, room.position.y - 1))
	if vertical.end.y > room.end.y:
		open_passage(Vector3i(x, 0, room.end.y - 1), Vector3i(x, 0, room.end.y))

func open_passage(room_cell: Vector3i, corridor_cell: Vector3i):
	if not has_passage_beside(room_cell, corridor_cell):
		UGen.doors[room_cell] = corridor_cell
		UGen.doors[corridor_cell] = room_cell

func has_passage_beside(room_cell: Vector3i, corridor_cell: Vector3i) -> bool:
	var min_distance := mini(corridor_width, 2)
	for link in UGen.room_links():
		var is_near_room_cell: bool = link.distance_to(room_cell) <= min_distance
		var is_near_corridor_cell: bool = UGen.room_links()[link].distance_to(corridor_cell) <= min_distance
		if is_near_room_cell and is_near_corridor_cell:
			return true
	return false
