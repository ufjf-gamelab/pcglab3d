extends "res://generation/generators/bsp_merged_dungeon_generator.gd"

func belongs_to_room(cell: Vector3i) -> bool:
	return rect_rooms.any(func(room): return room.grow(1).has_point(Vector2i(cell.x, cell.z)))

func open_passage(room_cell: Vector3i, corridor_cell: Vector3i):
	var portal_cell := corridor_cell + (corridor_cell - room_cell)
	if not has_passage_beside(room_cell, portal_cell):
		link_portals(room_cell, portal_cell)
