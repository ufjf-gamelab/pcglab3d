extends Node

const MIN_PARTITION := 12
const MIN_ROOM := 6
const ROOM_MARGIN := 3
const CORRIDOR_WIDTH := 2

const MAX_PARTITION := 30
const STOP_CHANCE := 0.3

var MAP_SIZE = 48

var partitions: Array[Rect2i] = []
var connections: Array[Dictionary] = []
var rect_rooms: Array[Rect2i] = []
var corridors := []

func generate_dungeon_bsp(gridmap: GridMap):
	UGen.portal_links = {}
	UGen.doors = {}
	UGen.rooms.clear()
	UGen.rooms_elements_pos.clear()
	gridmap.clear()

	UGen.set_map_size(MAP_SIZE)
	UGen.fill_map_with_solids(gridmap, MAP_SIZE)
	
	create_layout()
	while corridors.size() < rect_rooms.size() - 1:
		create_layout()
	
	for room in rect_rooms:
		add_room(gridmap, [room])
	add_corridors(gridmap)
	
	UGen.add_room_walls(gridmap, MAP_SIZE)

func add_corridors(gridmap: GridMap):
	for corridor in corridors:
		add_room(gridmap, corridor_rects(corridor))
		if corridor.size() == 1:
			link_corridor(corridor[0])
		else:
			link_l_corridor(corridor[0], corridor[1])

func create_layout():
	partitions.clear()
	connections.clear()
	rect_rooms.clear()
	corridors.clear()
	UGen.steps.clear()

	split(Rect2i(0, 0, MAP_SIZE, MAP_SIZE))
	for partition in partitions:
		create_room(partition)
	for connection in connections:
		create_corridor(rooms_inside(connection.first), rooms_inside(connection.second), connection.vertical)

func split(partition: Rect2i):
	var longest := maxi(partition.size.x, partition.size.y)
	if longest < MIN_PARTITION * 2:
		partitions.append(partition)
		return
	var is_whole_map = partition.get_area() == MAP_SIZE * MAP_SIZE
	if not is_whole_map and longest < MAX_PARTITION and randf() < STOP_CHANCE:
		partitions.append(partition)
		return

	var vertical := randf() < 0.5
	if partition.size.x > partition.size.y * 1.25:
		vertical = true
	elif partition.size.y > partition.size.x * 1.25:
		vertical = false

	var length := partition.size.x if vertical else partition.size.y
	if length < MIN_PARTITION * 2:
		vertical = not vertical
		length = partition.size.x if vertical else partition.size.y

	var min_cut := maxi(MIN_PARTITION, int(length * 0.3))
	var max_cut := mini(length - MIN_PARTITION, int(length * 0.7))
	var cut := randi_range(min_cut, max_cut)

	var first := partition
	var second := partition
	if vertical:
		first.size.x = cut
		second.position.x += cut
		second.size.x -= cut
	else:
		first.size.y = cut
		second.position.y += cut
		second.size.y -= cut

	var cut_start := Vector3i(second.position.x, 0, second.position.y)
	var cut_end := cut_start
	if vertical:
		cut_end.z = second.end.y
	else:
		cut_end.x = second.end.x
	UGen.add_step(UGen.Step.CUT, [cut_start, cut_end])

	split(first)
	split(second)
	connections.append({"first": first, "second": second, "vertical": vertical})

func rooms_inside(partition: Rect2i) -> Array[Rect2i]:
	return rect_rooms.filter(func(room): return partition.encloses(room))

func create_room(partition: Rect2i):
	var max_width := partition.size.x - ROOM_MARGIN * 2
	var min_width := maxi(MIN_ROOM, int(max_width * 0.5))
	var width := randi_range(min_width, max_width)

	var max_length := partition.size.y - ROOM_MARGIN * 2
	var min_length := maxi(MIN_ROOM, int(max_length * 0.5))
	var length := randi_range(min_length, max_length)

	var offset_x := randi_range(ROOM_MARGIN, partition.size.x - width - ROOM_MARGIN)
	var x := partition.position.x + offset_x

	var offset_y := randi_range(ROOM_MARGIN, partition.size.y - length - ROOM_MARGIN)
	var y := partition.position.y + offset_y

	var room := Rect2i(x, y, width, length)
	rect_rooms.append(room)
	UGen.add_step(UGen.Step.ROOM, UGen.rects_to_cells([room]))

func create_corridor(first_rooms: Array[Rect2i], second_rooms: Array[Rect2i], vertical: bool):
	var shortest := Rect2i()
	for a in first_rooms:
		for b in second_rooms:
			var corridor := corridor_between(a, b, vertical)
			if not corridor.has_area() or touches_something(corridor):
				continue
			if not shortest.has_area() or corridor.get_area() < shortest.get_area():
				shortest = corridor
	
	if shortest.has_area():
		add_corridor([shortest])
	else:
		create_l_corridor(first_rooms, second_rooms)

func create_l_corridor(first_rooms: Array[Rect2i], second_rooms: Array[Rect2i]):
	var shortest := []
	var shortest_area := 0
	for a in first_rooms:
		for b in second_rooms:
			for corridor in [l_corridor_between(a, b), l_corridor_between(b, a)]:
				if corridor.is_empty() or touches_something(corridor[0]) or touches_something(corridor[1]):
					continue
				var area: int = corridor[0].get_area() + corridor[1].get_area()
				if shortest.is_empty() or area < shortest_area:
					shortest = corridor
					shortest_area = area
	
	if not shortest.is_empty():
		add_corridor(shortest)

func add_corridor(corridor: Array):
	corridors.append(corridor)
	UGen.add_step(UGen.Step.CORRIDOR, UGen.rects_to_cells(corridor_rects(corridor)))

func corridor_rects(corridor: Array) -> Array:
	return corridor

func corridor_between(a: Rect2i, b: Rect2i, vertical: bool) -> Rect2i:
	var half := int(CORRIDOR_WIDTH / 2.0)
	if vertical:
		var min_y := maxi(a.position.y, b.position.y) + 1
		var max_y := mini(a.end.y, b.end.y) - 2
		if min_y > max_y:
			return Rect2i()
		var y := randi_range(min_y, max_y)
		var start := a.end.x + 1
		var end := b.position.x - 1
		return Rect2i(start, y - half, end - start, CORRIDOR_WIDTH)
	
	var min_x := maxi(a.position.x, b.position.x) + 1
	var max_x := mini(a.end.x, b.end.x) - 2
	if min_x > max_x:
		return Rect2i()
	var x := randi_range(min_x, max_x)
	var top := a.end.y + 1
	var bottom := b.position.y - 1
	return Rect2i(x - half, top, CORRIDOR_WIDTH, bottom - top)

func l_corridor_between(a: Rect2i, b: Rect2i) -> Array:
	var half := int(CORRIDOR_WIDTH / 2.0)
	var x := randi_range(b.position.x + 1, b.end.x - 2)
	var y := randi_range(a.position.y + 1, a.end.y - 2)
	
	var horizontal := Rect2i(x - half, y - half, CORRIDOR_WIDTH, CORRIDOR_WIDTH)
	if x >= a.end.x + 3:
		horizontal.position.x = a.end.x + 1
		horizontal.end.x = x - half + CORRIDOR_WIDTH
	elif x <= a.position.x - 4:
		horizontal.end.x = a.position.x - 1
	else:
		return []
	
	var vertical := Rect2i(x - half, y - half, CORRIDOR_WIDTH, CORRIDOR_WIDTH)
	if y >= b.end.y + 3:
		vertical.position.y = b.end.y + 1
		vertical.end.y = y - half + CORRIDOR_WIDTH
	elif y <= b.position.y - 4:
		vertical.end.y = b.position.y - 1
	else:
		return []
	
	return [horizontal, vertical]

func touches_something(corridor: Rect2i) -> bool:
	var with_walls := corridor.grow(1)
	for room in rect_rooms:
		if with_walls.intersects(room):
			return true
	for other in corridors:
		for part in other:
			if with_walls.intersects(part):
				return true
	return false

func link_corridor(corridor: Rect2i):
	var half := int(CORRIDOR_WIDTH / 2.0)
	var first := corridor.position
	var last := corridor.end - Vector2i.ONE
	if corridor.size.x > corridor.size.y:
		var y := first.y + half
		link_portals(Vector3i(first.x - 2, 0, y), Vector3i(first.x, 0, y))
		link_portals(Vector3i(last.x, 0, y), Vector3i(last.x + 2, 0, y))
	else:
		var x := first.x + half
		link_portals(Vector3i(x, 0, first.y - 2), Vector3i(x, 0, first.y))
		link_portals(Vector3i(x, 0, last.y), Vector3i(x, 0, last.y + 2))

func link_l_corridor(horizontal: Rect2i, vertical: Rect2i):
	var half := int(CORRIDOR_WIDTH / 2.0)
	var y := horizontal.position.y + half
	if horizontal.position.x < vertical.position.x:
		link_portals(Vector3i(horizontal.position.x - 2, 0, y), Vector3i(horizontal.position.x, 0, y))
	else:
		link_portals(Vector3i(horizontal.end.x + 1, 0, y), Vector3i(horizontal.end.x - 1, 0, y))
	
	var x := vertical.position.x + half
	if vertical.position.y < horizontal.position.y:
		link_portals(Vector3i(x, 0, vertical.position.y - 2), Vector3i(x, 0, vertical.position.y))
	else:
		link_portals(Vector3i(x, 0, vertical.end.y + 1), Vector3i(x, 0, vertical.end.y - 1))

func link_portals(a: Vector3i, b: Vector3i):
	UGen.portal_links[a] = b
	UGen.portal_links[b] = a

func add_room(gridmap: GridMap, shape: Array):
	var room: Array[Vector3i] = []
	for rect in shape:
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var cell := Vector3i(x, 0, y)
				if gridmap.get_cell_item(cell) != UGen.FLOOR_ID:
					gridmap.set_cell_item(cell, UGen.FLOOR_ID)
					room.append(cell)
	UGen.rooms.append(room)

func spawn_dungeon_elements(gridmap: GridMap):
	UGen.rooms_elements_quantity.clear()
	for index in UGen.rooms.size():
		var room: Array[Vector3i] = UGen.rooms[index].duplicate()
		var portals: Array[Vector3i] = room.filter(func(cell): return UGen.room_links().has(cell))
		var is_corridor := index >= rect_rooms.size()
		UGen.spawn_room_elements(gridmap, room, index, index == 0, portals, not is_corridor)
