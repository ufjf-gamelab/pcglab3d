extends Node

const MIN_PARTITION := 10
const MIN_ROOM := 6

const MAX_PARTITION := 30
const STOP_CHANCE := 0.3

var MAP_SIZE = 48

func generate_dungeon_bsp(gridmap: GridMap):
	UGen.portal_links = {}
	UGen.rooms.clear()
	UGen.rooms_elements_pos.clear()
	gridmap.clear()

	UGen.set_map_size(MAP_SIZE)
	UGen.fill_map_with_solids(gridmap, MAP_SIZE)
	
	for partition in split(Rect2i(0, 0, MAP_SIZE, MAP_SIZE)):
		create_room(gridmap, partition)
	
	UGen.add_room_walls(gridmap, MAP_SIZE)

func split(partition: Rect2i) -> Array[Rect2i]:
	var longest := maxi(partition.size.x, partition.size.y)
	if longest < MIN_PARTITION * 2:
		return [partition]
	if longest < MAX_PARTITION and randf() < STOP_CHANCE:
		return [partition]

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

	var leaves := split(first)
	leaves.append_array(split(second))
	return leaves

func create_room(gridmap: GridMap, partition: Rect2i):
	var max_width := partition.size.x - 2
	var min_width := maxi(MIN_ROOM, int(max_width * 0.5))
	var width := randi_range(min_width, max_width)

	var max_length := partition.size.y - 2
	var min_length := maxi(MIN_ROOM, int(max_length * 0.5))
	var length := randi_range(min_length, max_length)

	var free_x := partition.size.x - width - 1
	var offset_x := randi_range(1, free_x)
	var x := partition.position.x + offset_x

	var free_y := partition.size.y - length - 1
	var offset_y := randi_range(1, free_y)
	var y := partition.position.y + offset_y

	var room: Array[Vector3i] = []
	for room_x in range(x, x + width):
		for room_y in range(y, y + length):
			var cell := Vector3i(room_x, 0, room_y)
			gridmap.set_cell_item(cell, UGen.FLOOR_ID)
			room.append(cell)
	UGen.rooms.append(room)

func spawn_dungeon_elements(gridmap: GridMap):
	UGen.spawn_dungeon_elements(gridmap)
