extends "res://generation/generators/bsp_dungeon_generator.gd"

func corridor_rects(corridor: Array) -> Array:
	if corridor.size() == 1:
		return [stretch_straight(corridor[0])]
	return stretch_l(corridor[0], corridor[1])

func stretch_straight(corridor: Rect2i) -> Rect2i:
	if corridor.size.x > corridor.size.y:
		return corridor.grow_individual(1, 0, 1, 0)
	return corridor.grow_individual(0, 1, 0, 1)

func stretch_l(horizontal: Rect2i, vertical: Rect2i) -> Array:
	if horizontal.position.x < vertical.position.x:
		horizontal = horizontal.grow_side(SIDE_LEFT, 1)
	else:
		horizontal = horizontal.grow_side(SIDE_RIGHT, 1)

	if vertical.position.y < horizontal.position.y:
		vertical = vertical.grow_side(SIDE_TOP, 1)
	else:
		vertical = vertical.grow_side(SIDE_BOTTOM, 1)
	return [horizontal, vertical]

func link_portals(a: Vector3i, b: Vector3i):
	var corridor_door := (a + b) / 2
	var room_door := a if is_inside_room(a) else b
	UGen.doors[room_door] = corridor_door
	UGen.doors[corridor_door] = room_door

func is_inside_room(cell: Vector3i) -> bool:
	return rect_rooms.any(func(room): return room.has_point(Vector2i(cell.x, cell.z)))
