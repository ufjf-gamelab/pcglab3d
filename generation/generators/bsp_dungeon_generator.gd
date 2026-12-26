extends Node

const MIN_PARTITION := 12
const MIN_ROOM := 6
const ROOM_MARGIN := 3
const CORRIDOR_WIDTH := 3

const MAX_PARTITION := 30
const STOP_CHANCE := 0.3

var MAP_SIZE = 48

var rect_rooms: Array[Rect2i] = []
var corridors: Array[Rect2i] = []

func generate_dungeon_bsp(gridmap: GridMap):
	UGen.portal_links = {}
	UGen.rooms.clear()
	UGen.rooms_elements_pos.clear()
	rect_rooms.clear()
	corridors.clear()
	gridmap.clear()

	UGen.set_map_size(MAP_SIZE)
	UGen.fill_map_with_solids(gridmap, MAP_SIZE)
	
	split(Rect2i(0, 0, MAP_SIZE, MAP_SIZE))
	
	for room in rect_rooms:
		add_room(gridmap, room)
	for corridor in corridors:
		add_room(gridmap, corridor)
		link_corridor(corridor)
	
	UGen.add_room_walls(gridmap, MAP_SIZE)

func split(partition: Rect2i) -> Array[Rect2i]:
	var longest := maxi(partition.size.x, partition.size.y)
	if longest < MIN_PARTITION * 2:
		return [create_room(partition)]
	var is_whole_map = partition.get_area() == MAP_SIZE * MAP_SIZE
	if not is_whole_map and longest < MAX_PARTITION and randf() < STOP_CHANCE:
		return [create_room(partition)]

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

	var first_rooms := split(first)
	var second_rooms := split(second)
	create_corridor(first_rooms, second_rooms, vertical)
	return first_rooms + second_rooms

func create_room(partition: Rect2i) -> Rect2i:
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
	return room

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
		corridors.append(shortest)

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

func touches_something(corridor: Rect2i) -> bool:
	for other in rect_rooms + corridors:
		if corridor.grow(1).intersects(other):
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

func link_portals(a: Vector3i, b: Vector3i):
	UGen.portal_links[a] = b
	UGen.portal_links[b] = a

func add_room(gridmap: GridMap, rect: Rect2i):
	var room: Array[Vector3i] = []
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var cell := Vector3i(x, 0, y)
			gridmap.set_cell_item(cell, UGen.FLOOR_ID)
			room.append(cell)
	UGen.rooms.append(room)

func spawn_dungeon_elements(gridmap: GridMap):
	UGen.rooms_elements_quantity.clear()
	for index in UGen.rooms.size():
		var room: Array[Vector3i] = UGen.rooms[index].duplicate()
		var portals: Array[Vector3i] = room.filter(func(cell): return UGen.portal_links.has(cell))
		var is_corridor := index >= rect_rooms.size()
		UGen.spawn_room_elements(gridmap, room, index, index == 0, portals, not is_corridor)
