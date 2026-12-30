extends Node

# IDs Array de Structures
const WALL_ID = 0
const SOLID_ID = 1
const FLOOR_ID = 2
const COIN_ID = 3
const NPC_ID = 4
const PORTAL_ID = 5
const PLAYER_SPAWN_ID = 6
const BANNER_ID = 7

const ATTEMPTS = 200 # Número de tentativas de geração de salas

var MAP_SIZE = 40 * SCALE_FACTOR # Tamanho do mapa
const ROOM_COUNT = 9 # Número de salas
const BUILD_MARGIN = 30
var BUILD_AREA = Rect2i(-BUILD_MARGIN, -BUILD_MARGIN, MAP_SIZE + 2 * BUILD_MARGIN, MAP_SIZE + 2 * BUILD_MARGIN)
const ROOM_SIDES: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.FORWARD, Vector3i.BACK]

# Fator de escala
const SCALE_FACTOR = 1

# Posições dos tiles que compõe as salas
var rooms = [] # Array[Array[Vector3i]
# Posições dos elementos de cada sala
var rooms_elements_pos = []

# Conexão entre portais
var portal_links: Dictionary = {}
var firstPortal: Vector3i
var lastPortal: Vector3i

var doors: Dictionary = {}

# Proporção de elemento e número de tiles
var ENEMIES_RATE = UHeat.MAX_DISTANCE[UHeat.ENEMIES] * UHeat.MAX_DISTANCE[UHeat.ENEMIES]
var COINS_RATE = UHeat.MAX_DISTANCE[UHeat.COINS] * UHeat.MAX_DISTANCE[UHeat.COINS]
var BANNERS_RATE = UHeat.MAX_DISTANCE[UHeat.BANNERS] * UHeat.MAX_DISTANCE[UHeat.BANNERS]

# Um elemento a mais a cada N tiles
var rate_element_tiles = {
	UHeat.ENEMIES: ENEMIES_RATE,
	UHeat.COINS: COINS_RATE,
	UHeat.BANNERS: BANNERS_RATE
}

# Quantidade de elementos em cada sala
var rooms_elements_quantity = {}

# Mapas de influência dos elementos
var room_coins_heatmap = {}
var room_banners_heatmap = {}
var room_enemies_heatmap = {}
var room_entry_portals_heatmap = {}
var room_exit_portals_heatmap = {}

# Tipo de posicionamento de elementos
enum Spawn { RANDOM, SMART }
var SPAWN: Spawn = Spawn.RANDOM

enum Step { CUT, ROOM, CORRIDOR, PORTALS, OBJECTS }
var steps: Array[Dictionary] = []

func add_step(type: Step, cells: Array):
	if cells.is_empty():
		return
	steps.append({"type": type, "cells": cells.duplicate()})

func rects_to_cells(rects: Array) -> Array:
	var cells := {}
	for rect in rects:
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				cells[Vector3i(x, 0, z)] = true
	return cells.keys()

func has_doors() -> bool:
	return not doors.is_empty()

func room_links() -> Dictionary:
	return doors if has_doors() else portal_links

func refresh_rooms(gridmap: GridMap):
	var claimed := {}
	for room in rooms:
		for cell in room:
			if gridmap.get_cell_item(cell) >= FLOOR_ID:
				claimed[cell] = true

	for index in rooms.size():
		var room: Array[Vector3i] = []
		for cell in rooms[index]:
			if gridmap.get_cell_item(cell) >= FLOOR_ID:
				room.append(cell)
		var queue := room.duplicate()
		while not queue.is_empty():
			var cell: Vector3i = queue.pop_front()
			for side in ROOM_SIDES:
				var neighbor := cell + side
				if not claimed.has(neighbor) and gridmap.get_cell_item(neighbor) >= FLOOR_ID:
					claimed[neighbor] = true
					room.append(neighbor)
					queue.append(neighbor)
		rooms[index] = room

func update_elements_pos(gridmap: GridMap):
	for i in range(rooms.size()):
		update_room_elements_pos(gridmap, i)

func update_room_elements_pos(gridmap: GridMap, index: int):
	var elements_pos = rooms_elements_pos[index]
	elements_pos["coin_pos"].clear()
	elements_pos["banner_pos"].clear()
	elements_pos["npc_pos"].clear()
	
	for pos in rooms[index]:
		match gridmap.get_cell_item(pos):
			NPC_ID:
				elements_pos["npc_pos"].append(pos)
			COIN_ID:
				elements_pos["coin_pos"].append(pos)
			BANNER_ID:
				elements_pos["banner_pos"].append(pos)

func clear_elements_pos():
	for room in rooms_elements_pos:
		room["coin_pos"].clear()
		room["banner_pos"].clear()
		room["npc_pos"].clear()

func set_map_size(size: int):
	MAP_SIZE = size
	BUILD_AREA = Rect2i(-BUILD_MARGIN, -BUILD_MARGIN, size + 2 * BUILD_MARGIN, size + 2 * BUILD_MARGIN)

func room_grid_side(room_count: int) -> int:
	return ceili(sqrt(room_count))

func setup_room_grid(room_count: int, max_room_size: int) -> int:
	var cell_size := max_room_size + 2
	set_map_size(room_grid_side(room_count) * cell_size)
	return cell_size

func room_cell_origin(index: int, room_count: int, cell_size: int) -> Vector2i:
	var side := room_grid_side(room_count)
	return Vector2i(index % side, int(index / float(side))) * cell_size

# Preenche o espaço todo do mapa com paredes sólidas
func fill_map_with_solids(grid: GridMap, size: int):
	for x in range(size):
		for z in range(size):
			grid.set_cell_item(Vector3i(x, 0, z), SOLID_ID)

# Adiciona paredes internas
func add_room_walls(grid: GridMap, size: int):
	for x in range(size):
		for z in range(size):
			var pos = Vector3i(x, 0, z)
			var id = grid.get_cell_item(pos)
			
			# Se é um bloco preto e tem chão em volta, vira parede
			if id == UGen.SOLID_ID:
				if is_touching_floor(grid, x, z):
					grid.set_cell_item(pos, UGen.WALL_ID)

# Verifica se tem chão na vizinhança
func is_touching_floor(grid: GridMap, x: int, z: int) -> bool:
	# Percorre de x-1 até x+1 e z-1 até z+1
	for offset_x in [-1, 0, 1]:
		for offset_z in [-1, 0, 1]:
			
			# Pula a checagem do próprio bloco central (0,0)
			if offset_x == 0 and offset_z == 0:
				continue
			
			var neighbor_pos = Vector3i(x + offset_x, 0, z + offset_z)
			var neighbor_id = grid.get_cell_item(neighbor_pos)
			
			# Se algum vizinho for chão, retorna verdadeiro
			if (neighbor_id == UGen.FLOOR_ID or neighbor_id == UGen.COIN_ID or neighbor_id == UGen.PORTAL_ID 
			or neighbor_id == UGen.NPC_ID or neighbor_id == UGen.PLAYER_SPAWN_ID or neighbor_id == UGen.BANNER_ID):
				return true
				
	return false

# Posiciona elementos na dungeon
func spawn_dungeon_elements(gridmap: GridMap):
	rooms_elements_quantity.clear()
	
	# Inicia true para spawnar player na primeira sala
	var spawn_player = true
	
	for i in range(UGen.rooms.size()):
		spawn_room_elements(gridmap, UGen.rooms[i].duplicate(), i, spawn_player)
		spawn_player = false
		
	# Linka os dois últimos portais
	UGen.portal_links[UGen.lastPortal] = UGen.firstPortal
	UGen.portal_links[UGen.firstPortal] = UGen.lastPortal

# Posiciona elementos na sala
func spawn_room_elements(gridmap: GridMap, available_spots: Array[Vector3i], room_index: int, spawn_player: bool = false, linked_portals: Array[Vector3i] = [], with_banners: bool = true):
	room_coins_heatmap = {}
	room_banners_heatmap = {}
	room_enemies_heatmap = {}
	room_entry_portals_heatmap = {}
	room_exit_portals_heatmap = {}
	UHeat.set_search_area(room_index)
	
	var room_portals: Array[Vector3i]
	var exits: Array[Vector3i]
	if linked_portals.is_empty():
		room_portals = _handle_room_portals_spawn(gridmap, available_spots)
		if room_portals.size() == 0:
			return
		exits = [room_portals[1]]
	else:
		room_portals = _place_linked_portals(gridmap, available_spots, linked_portals)
		exits = linked_portals
	# Captura o heatmap do portal de entrada recém criado
	room_entry_portals_heatmap = UHeat.heatmaps[UHeat.ENTRY_PORTALS].back()
	# Captura o heatmap do portal de saída recém criado
	room_exit_portals_heatmap = UHeat.heatmaps[UHeat.EXIT_PORTALS].back()
	
	# Caulcula a quantidade de elementos da sala
	_calculate_elements_quantity(room_index, available_spots.size())
	var room_elements_quantity = rooms_elements_quantity[room_index]
	
	# Embaralha os locais disponíveis
	available_spots.shuffle()
	
	# Moedas: longe da entrada, espalhadas entre si
	var coins_recipe = SpawnRecipe.new(
		UHeat.COINS, UGen.COIN_ID,                             
		SpawnRecipe.Selection.GREATEST,      
		[],                                
		[room_entry_portals_heatmap, room_exit_portals_heatmap],      
		true,                              
		SpawnRecipe.SpawnMode.FIXED_QUANTITY
	)
	
	var room_coins_pos = coins_recipe.execute(gridmap, room_elements_quantity[UHeat.COINS], available_spots)
	room_coins_heatmap = UHeat.heatmaps[UHeat.COINS].back()
 
	# Inimigos: longe da entrada, próximos às moedas, espalhados entre si
	var enemies_recipe = SpawnRecipe.new(
		UHeat.ENEMIES, UGen.NPC_ID,                           
		SpawnRecipe.Selection.GREATEST,    
		[room_coins_heatmap],             
		[room_entry_portals_heatmap, room_exit_portals_heatmap],      
		true,                              
		SpawnRecipe.SpawnMode.FIXED_QUANTITY
	)

	var room_enemies_pos = enemies_recipe.execute(gridmap, room_elements_quantity[UHeat.ENEMIES], available_spots)
	room_enemies_heatmap = UHeat.heatmaps[UHeat.ENEMIES].back()
 
	# Estandartes: longe de ambos os portais, espalhados entre si
	var room_portals_heatmap = UHeat.sum_heatmaps(room_entry_portals_heatmap, room_exit_portals_heatmap)
	var banners_recipe = SpawnRecipe.new(
		UHeat.BANNERS, UGen.BANNER_ID,                                            
		SpawnRecipe.Selection.GREATEST,                   
		[],                                             
		[room_portals_heatmap],                          
		true,                                            
		SpawnRecipe.SpawnMode.UNTIL_NO_VALID_TILE,       
		func(tile, heatmap):                             
			return (is_zero_approx(heatmap[tile]) and
				UHeat.has_neighbor_below_zero(tile, heatmap))
	)

	var room_banners_pos = []
	if with_banners:
		room_banners_pos = banners_recipe.execute(gridmap, room_elements_quantity[UHeat.BANNERS], available_spots)
	else:
		room_elements_quantity[UHeat.BANNERS] = 0
		UHeat.heatmaps[UHeat.BANNERS].append({})
	room_banners_heatmap = UHeat.heatmaps[UHeat.BANNERS].back()
	
	# Salva posições dos elementos da sala
	var elements_pos = {
		"portal1_pos": room_portals[0],
		"portal2_pos": room_portals[1],
		"exits_pos": exits,
		"coin_pos": room_coins_pos,
		"npc_pos": room_enemies_pos,
		"banner_pos": room_banners_pos
	}
	rooms_elements_pos.append(elements_pos)
	
	# Cria heatmap combinado de todos os elementos da sala
	var combined_heat = UHeat.create_combined_heatmap([room_coins_heatmap], [room_enemies_heatmap])
	UHeat.heatmaps["combined"].append(combined_heat) 

	# Posiciona o spawn do player se for nesta sala 
	if spawn_player and available_spots.size() > 0:
		var player_recipe = SpawnRecipe.new(
			UHeat.PLAYER, UGen.PLAYER_SPAWN_ID,
			SpawnRecipe.Selection.BALANCED,
			[],
			[room_entry_portals_heatmap, room_exit_portals_heatmap, room_enemies_heatmap],
			false,
			SpawnRecipe.SpawnMode.FIXED_QUANTITY
		)
		player_recipe.execute(gridmap, 1, available_spots)

func move_portal(from: Vector3i, to: Vector3i):
	if portal_links.has(from):
		portal_links[to] = portal_links[from]
		portal_links.erase(from)
	for key in portal_links:
		if portal_links[key] == from:
			portal_links[key] = to
	for room in rooms_elements_pos:
		if room.portal1_pos == from:
			room.portal1_pos = to
		if room.portal2_pos == from:
			room.portal2_pos = to
		var exit_index: int = room.exits_pos.find(from)
		if exit_index != -1:
			room.exits_pos[exit_index] = to

func unlink_portal(cell: Vector3i):
	portal_links.erase(cell)
	for from in portal_links.keys():
		if portal_links[from] == cell:
			portal_links.erase(from)

func is_portal_linked(cell: Vector3i) -> bool:
	return portal_links.has(cell) or cell in portal_links.values()

func _place_linked_portals(gridmap: GridMap, available_spots: Array[Vector3i], portals: Array[Vector3i]) -> Array[Vector3i]:
	var entry := portals[0]
	var exit := portals[0]
	for a in portals:
		if not has_doors():
			gridmap.set_cell_item(a, UGen.PORTAL_ID)
		available_spots.erase(a)
		for b in portals:
			if a.distance_squared_to(b) > entry.distance_squared_to(exit):
				entry = a
				exit = b
	if not has_doors():
		add_step(Step.PORTALS, portals)
	
	UHeat.heatmaps[UHeat.ENTRY_PORTALS].append(UHeat.create_heatmap_bfs(gridmap, entry, UHeat.ENTRY_PORTALS))
	UHeat.heatmaps[UHeat.EXIT_PORTALS].append(UHeat.exit_portals_heatmap(gridmap, entry, portals))
	return [entry, exit]

# Posiciona portais em uma sala
func _handle_room_portals_spawn(gridmap: GridMap, available_spots: Array[Vector3i]) -> Array[Vector3i]:
	var portal1_pos = Vector3i()
	var portal2_pos = Vector3i()
	var max_dist_sq = -1.0
	
	# Compara todos os pontos com todos os pontos para achar a maior distância
	if available_spots.size() >= 2:
		for i in range(available_spots.size()):
			for j in range(i + 1, available_spots.size()):
				var p1 = available_spots[i]
				var p2 = available_spots[j]
				var dist = Vector3(p1).distance_squared_to(Vector3(p2))
				
				if dist > max_dist_sq:
					max_dist_sq = dist
					portal1_pos = p1
					portal2_pos = p2
		
		# Posiciona os portais
		gridmap.set_cell_item(portal1_pos, UGen.PORTAL_ID)
		gridmap.set_cell_item(portal2_pos, UGen.PORTAL_ID)
		add_step(Step.PORTALS, [portal1_pos, portal2_pos])
		
		var curr_portal_keys = UGen.portal_links.keys()
		if len(curr_portal_keys) == 0:
			UGen.firstPortal = portal1_pos
			UGen.lastPortal = portal2_pos
			UGen.portal_links[portal1_pos] = null
			UGen.portal_links[portal2_pos] = null
		else:
			UGen.portal_links[UGen.lastPortal] = portal1_pos
			UGen.portal_links[portal1_pos] = UGen.lastPortal
			UGen.lastPortal = portal2_pos
		
		# Remove as posições usadas pelos portais
		available_spots.erase(portal1_pos)
		available_spots.erase(portal2_pos)
		
		# Cria heatmap do portal de entrada (portal1)
		var portal1_heat = UHeat.create_heatmap_bfs(gridmap, portal1_pos, UHeat.ENTRY_PORTALS)
		UHeat.heatmaps[UHeat.ENTRY_PORTALS].append(portal1_heat)
		
		# Cria heatmap do portal de saída (portal2)
		var portal2_heat = UHeat.create_heatmap_bfs(gridmap, portal2_pos, UHeat.EXIT_PORTALS)
		UHeat.heatmaps[UHeat.EXIT_PORTALS].append(portal2_heat)
		
		return [portal1_pos, portal2_pos]
	else:
		return []

# Calcula a quantidade de elementos em cada sala
func _calculate_elements_quantity(room_index: int, tile_count: int):
	rooms_elements_quantity[room_index] = {
		UHeat.ENEMIES: max(1, tile_count / rate_element_tiles[UHeat.ENEMIES]),
		UHeat.COINS:   max(1, tile_count / rate_element_tiles[UHeat.COINS]),
		UHeat.BANNERS: max(1, tile_count / rate_element_tiles[UHeat.BANNERS])
	}
