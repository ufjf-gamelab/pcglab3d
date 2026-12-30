extends Node

const BORDER_MARGIN = 1 # Borda mínima do tile de chão

var ROOM_MIN_WIDTH = 8 * UGen.SCALE_FACTOR
var ROOM_MAX_WIDTH = 10 * UGen.SCALE_FACTOR
var ROOM_MIN_LENGTH = 8 * UGen.SCALE_FACTOR
var ROOM_MAX_LENGTH = 10 * UGen.SCALE_FACTOR

var rect_rooms := [] # Array[Array[Rect2i]]

# Gera N salas da dungeon
func generate_dungeon(gridmap: GridMap, room_count: int = UGen.ROOM_COUNT):
	UGen.portal_links = {}
	UGen.doors = {}
	
	# Limpa lista de salas
	rect_rooms.clear()
	
	# Limpa as salas existentes e seus elementos
	UGen.rooms.clear()
	UGen.rooms_elements_pos.clear()
	UGen.steps.clear()
	
	# Limpa todo o GridMap
	gridmap.clear()
	
	var cell_size := UGen.setup_room_grid(room_count, maxi(ROOM_MAX_WIDTH, ROOM_MAX_LENGTH))
	
	# Preenche o mapa todo com paredes de solo
	UGen.fill_map_with_solids(gridmap, UGen.MAP_SIZE)
	
	for index in room_count:
		var origin := UGen.room_cell_origin(index, room_count, cell_size)
		
		# Escolhe aleatoriamente um tipo de sala
		var room_type = randi() % 3
		var shape: Array[Rect2i] = []
		
		match room_type:
			0: shape = create_rect_room(origin, cell_size)
			1: shape = create_cross_room(origin, cell_size)
			2: shape = create_t_room(origin, cell_size)
		
		# Cria a sala
		create_shape(gridmap, shape)
		UGen.add_step(UGen.Step.ROOM, UGen.rects_to_cells(shape))
		
		# Adiciona sala no array de salas
		rect_rooms.append(shape)

	# Cria paredes 'internas'
	UGen.add_room_walls(gridmap, UGen.MAP_SIZE)
	
# Cria sala retangular
func create_rect_room(origin: Vector2i, cell_size: int) -> Array[Rect2i]:
	var w = randi_range(ROOM_MIN_WIDTH, ROOM_MAX_WIDTH)
	var h = randi_range(ROOM_MIN_LENGTH, ROOM_MAX_LENGTH)
	var x = origin.x + randi_range(BORDER_MARGIN, cell_size - w - BORDER_MARGIN)
	var y = origin.y + randi_range(BORDER_MARGIN, cell_size - h - BORDER_MARGIN)
	
	return [Rect2i(x, y, w, h)]

# Cria sala em cruz
func create_cross_room(origin: Vector2i, cell_size: int) -> Array[Rect2i]:
	var length = randi_range(ROOM_MIN_LENGTH * UGen.SCALE_FACTOR, ROOM_MAX_LENGTH * UGen.SCALE_FACTOR)
	var thickness = randi_range(max(3, int(length * 0.33)), int(length * 0.5))

	var cx = origin.x + randi_range(int(length * 0.5) + BORDER_MARGIN, cell_size - (length - int(length * 0.5)) - BORDER_MARGIN)
	var cy = origin.y + randi_range(int(length * 0.5) + BORDER_MARGIN, cell_size - (length - int(length * 0.5)) - BORDER_MARGIN)

	var rect_h = Rect2i(cx - int(length * 0.5), cy - int(thickness * 0.5), length, thickness)
	var rect_v = Rect2i(cx - int(thickness * 0.5), cy - int(length * 0.5), thickness, length)

	return [rect_h, rect_v]

# Cria sala em T
func create_t_room(origin: Vector2i, cell_size: int) -> Array[Rect2i]:
	var total_w = randi_range(ROOM_MIN_WIDTH * UGen.SCALE_FACTOR, ROOM_MAX_WIDTH * UGen.SCALE_FACTOR)
	var total_h = randi_range(ROOM_MIN_LENGTH * UGen.SCALE_FACTOR, ROOM_MAX_LENGTH * UGen.SCALE_FACTOR)

	var top_h = randi_range(max(3, int(total_h * 0.33)), int(total_h * 0.5))
	var stem_h = total_h - top_h

	var stem_w = randi_range(max(3, int(total_w * 0.33)), int(total_w * 0.5))

	var x = origin.x + randi_range(BORDER_MARGIN, cell_size - total_w - BORDER_MARGIN)
	var y = origin.y + randi_range(BORDER_MARGIN, cell_size - total_h - BORDER_MARGIN)

	var rect_top = Rect2i(x, y, total_w, top_h)
	var rect_stem = Rect2i(x + int(total_w * 0.5) - int(stem_w * 0.5), y + top_h, stem_w, stem_h)

	return [rect_top, rect_stem]

func spawn_dungeon_elements(gridmap: GridMap):
	dungeon_room_rects_to_tiles()
	UGen.spawn_dungeon_elements(gridmap)

# Cria sala no GridMap
func create_shape(grid: GridMap, shape: Array[Rect2i]):
	for rect in shape:
		# Preenche com chão
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				grid.set_cell_item(Vector3i(x, 0, z), UGen.FLOOR_ID)

func dungeon_room_rects_to_tiles():
	for room in rect_rooms:
		UGen.rooms.append(room_rects_to_tiles(room))

func room_rects_to_tiles(shape: Array[Rect2i]):
	var available_spots: Array[Vector3i] = []
	
	# Coleta todos os blocos de chão disponíveis na forma da sala
	for rect in shape:
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				var pos = Vector3i(x, 0, z)
				# Evita duplicatas
				if not pos in available_spots:
					available_spots.append(pos)
					
	return available_spots

func set_room_size(min_size: int, max_size: int):
	ROOM_MIN_WIDTH  = min_size;  
	ROOM_MAX_WIDTH  = max_size
	ROOM_MIN_LENGTH = min_size;  
	ROOM_MAX_LENGTH = max_size
