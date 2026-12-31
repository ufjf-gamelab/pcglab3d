extends Node3D


@onready var gridmap := $NavigationRegion3D/GridMap
@onready var builder: Builder = $Builder
@onready var edit_camera := $View/EditCamera
@onready var creation_ui := $UI/CreationUI
@onready var game_hud := $UI/GameHUD
@onready var view := $View
@onready var touch_gestures: TouchGestures = $TouchGestures
@onready var nav_region: NavigationRegion3D = $NavigationRegion3D
@onready var health_bar: ProgressBar = $UI/GameHUD/LightBar
@onready var coins_ui: HBoxContainer = $UI/GameHUD/Coins
@onready var life_hearts: HBoxContainer = $UI/GameHUD/LifeHearts
@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun := $Sun
@onready var victory_screen: Control = $UI/VictoryScreen
@onready var action_menu: ActionMenu = $ActionMenu
@onready var edit_tools: EditTools = $EditTools
@onready var dresser: DungeonDresser = $DungeonDresser
@onready var portal_links: PortalLinks = $PortalLinks
@onready var path_visualizer := $PathVisualizer
@onready var heatmap_visualizer := $HeatmapVisualizer
@onready var step_view: StepView = $StepView
@onready var experiment_screen: ExperimentScreen = $ExperimentScreen


# Total de moedas na dungeon
var total_coins: int = 0
# Moedas coletadas
var collected_coins = 0


# Define se ao sair do modo jogável, restaura o gridmap original ou não
const RESET_ON_TOGGLE_OR_DIE := true


var active_room := -1

# Vidas do player (corações)
var saved_life: int = 0  

# Modo de jogo
enum Mode { CREATION, PLAY }
var mode = Mode.CREATION


# Ações do menu lateral
const INPUT_ACTIONS: Array[StringName] = [
	&"generate_dungeon", &"toggle_mode",
	&"show_enemies_heatmaps", &"show_coins_heatmaps", &"show_banners_heatmaps",
	&"show_portals_heatmaps", &"recalculate_heatmaps",
	&"pathfinding", &"toggle_experiment",
	&"save", &"load",
	&"structure_1", &"structure_2", &"structure_3", &"structure_4",
	&"structure_5", &"structure_6", &"structure_7",
]

const STRUCTURE_KEYS := {
	&"structure_1": UGen.WALL_ID, &"structure_2": UGen.FLOOR_ID, &"structure_3": UGen.COIN_ID,
	&"structure_4": UGen.NPC_ID, &"structure_5": UGen.PORTAL_ID, &"structure_6": UGen.PLAYER_SPAWN_ID,
	&"structure_7": UGen.BANNER_ID,
}


const EDIT_ACTIONS: Array[StringName] = [
	&"show_enemies_heatmaps", &"show_coins_heatmaps", &"show_banners_heatmaps",
	&"show_portals_heatmaps", &"recalculate_heatmaps", &"pathfinding",
	&"tool_select", &"tool_build", &"tool_erase", &"tool_link", &"tool_move",
	&"structure_1", &"structure_2", &"structure_3", &"structure_4",
	&"structure_5", &"structure_6", &"structure_7",
]


# Modo construção
var tool := Builder.Tool.SELECT
var selected_room := -1
var show_links := true
var show_path := true
var auto_heatmap := true
var chart_open := false
var experiment_open := false

func _ready():
	UHeat.heatmap_multimesh = $HeatmapVisualizer/HeatmapMultiMesh
	enter_creation_mode()
	edit_tools.chart_opened.connect(_on_chart_opened)
	edit_tools.chart_closed.connect(_on_chart_closed)
	edit_tools.chart_plotter.room_changed.connect(_on_chart_room_changed)
	experiment_screen.running_changed.connect(action_menu.set_modes_locked)
	experiment_screen.open_requested.connect(_open_experiment_run)
	victory_screen.get_node("Content/BackButton").pressed.connect(_on_back_button_pressed)
	action_menu.action_pressed.connect(_run_action)
	action_menu.tool_pressed.connect(_set_tool)
	action_menu.structure_pressed.connect(_on_structure_pressed)
	builder.structure_changed.connect(_on_structure_changed)
	builder.cell_hovered.connect(_on_cell_hovered)
	builder.cell_changed.connect(_on_cell_changed)
	builder.cell_selected.connect(_on_cell_selected)
	builder.move_started.connect(_on_move_started)
	builder.move_canceled.connect(_on_move_canceled)
	action_menu.generator_panel.set_seed(edit_tools.dungeon_seed)
	builder.edit_requested.connect(action_menu.step_player.finish)
	action_menu.path_type_changed.connect(_on_path_type_changed)
	action_menu.step_player.step_changed.connect(_on_step_changed)
	dresser.entity_placed.connect(_on_entity_placed)
	generate_dungeon()

func generate_dungeon():
	var panel := action_menu.generator_panel
	var old_map_size: int = UGen.MAP_SIZE
	panel.cancel_pending()
	edit_tools.dungeon_seed = panel.get_seed()
	UGen.SPAWN = panel.get_spawn_mode() as UGen.Spawn
	edit_tools.on_generate_dungeon_pressed(panel.selected_generator.id, panel.get_room_size(), panel.get_map_size(), panel.get_corridor_type(), panel.are_rooms_connected(), panel.get_bsp_settings())
	panel.set_seed(edit_tools.used_seed)
	action_menu.step_player.set_steps(UGen.steps)
	action_menu.set_portals_available(not UGen.has_doors())
	action_menu.set_layers(UHeat.visible_layers)
	if UGen.MAP_SIZE != old_map_size:
		view.fit_map()
	selected_room = mini(selected_room, UGen.rooms.size() - 1)
	_show_room_info()

func _on_step_changed(index: int):
	step_view.show_step(action_menu.step_player.steps, index)
	_apply_visualization()
	_apply_builder_state()

func _on_path_type_changed(type: int):
	edit_tools.PATH_TYPE = type as EditTools.Pathfing
	edit_tools.refresh_chart()

func _on_back_button_pressed():
	get_tree().paused = false
	victory_screen.visible = false
	toggle_mode()

func show_selector():
	builder.selector_container.visible = tool == Builder.Tool.BUILD

func hide_selector():
	builder.selector.visible = false
	builder.selector_container.visible = false

func _on_portal_body_entered(body: Node3D, portal_pos: Vector3i):
	if body.name == "Player" and not body.portal_cooldown:
		var arrival = UGen.portal_links.get(portal_pos)
		if arrival == null:
			return
		
		var room := _room_of(arrival)
		if room != -1:
			_activate_room_portals(room)
		body.teleport_to(arrival)
		_show_room(room)

func _on_entity_placed(entity: Node3D, cell: Vector3i):
	if entity.is_in_group("Coins"):
		entity.collect_coin.connect(_on_player_collect_coin)
	elif entity.is_in_group("Portals"):
		entity.portal_cell = cell
		entity.mesh.visible = UGen.is_portal_linked(cell)
		entity.get_node("Area3D").body_entered.connect(_on_portal_body_entered.bind(cell))
	elif entity.is_in_group("Players"):
		entity.health.life_changed.connect(_on_player_update_life)
		var lantern: Lantern = entity.equipment.find_item(Lantern)
		if lantern:
			lantern.fuel_changed.connect(_on_player_update_fuel)

func _player() -> Player:
	return get_tree().get_first_node_in_group("Players")

func _show_room(index: int):
	active_room = -1 if UGen.has_doors() else index
	_apply_active_room()

func _apply_active_room():
	for index in dresser.room_groups.size():
		dresser.room_groups[index].visible = _is_room_visible(index)

func _is_room_visible(index: int) -> bool:
	return active_room == -1 or index == active_room

func _room_of(cell: Vector3i) -> int:
	for index in UGen.rooms.size():
		if Vector3i(cell.x, 0, cell.z) in UGen.rooms[index]:
			return index
	return -1

func _on_player_update_fuel(curr_fuel):
	health_bar.value = curr_fuel

func _on_player_collect_coin():
	collected_coins += 1
	coins_ui.update_coin_count(collected_coins)
	if collected_coins >= total_coins:
		victory_screen.visible = true
		get_tree().paused = true

func _on_player_update_life(curr_life):
	life_hearts.update_hearts(curr_life)
	if (curr_life <= 0):
		await get_tree().create_timer(2.0).timeout
		toggle_mode()

func _unhandled_input(event):
	for action in INPUT_ACTIONS:
		if event.is_action_pressed(action, false, not edit_tools.LAYER_ACTIONS.has(action)):
			_run_action(action)

func _run_action(action: StringName):
	if experiment_screen.running:
		return
	if experiment_open and action not in [&"toggle_experiment", &"toggle_mode"]:
		return
	if action != &"toggle_mode" and mode != Mode.CREATION:
		return
	if action in EDIT_ACTIONS:
		action_menu.step_player.finish()

	match action:
		&"generate_dungeon":
			generate_dungeon()
		&"random_seed":
			action_menu.generator_panel.set_seed(randi())
			generate_dungeon()
		&"toggle_mode":
			if experiment_open:
				_set_experiment_open(false)
			action_menu.step_player.finish()
			edit_tools.clear_heatmaps()
			action_menu.set_layers([])
			toggle_mode()
		&"show_enemies_heatmaps", &"show_coins_heatmaps", &"show_banners_heatmaps", &"show_portals_heatmaps":
			edit_tools.toggle_layer(action, Input.is_key_pressed(KEY_CTRL))
			action_menu.set_layers(UHeat.visible_layers)
			edit_tools.refresh_chart()
		&"hide_heatmaps":
			edit_tools.clear_heatmaps()
			action_menu.set_layers([])
			edit_tools.refresh_chart()
		&"recalculate_heatmaps":
			edit_tools.recalculate_heatmaps()
		&"pathfinding":
			edit_tools.on_pathfinding_pressed()
		&"toggle_experiment":
			_set_experiment_open(not experiment_open)
		&"save":
			builder.save_map()
		&"load":
			builder.load_map()
			UGen.steps.clear()
			action_menu.step_player.set_steps(UGen.steps)
		&"reset_map":
			action_menu.generator_panel.set_seed(edit_tools.used_seed)
			generate_dungeon()
		&"tool_select":
			_set_tool(Builder.Tool.SELECT)
		&"tool_build":
			_set_tool(Builder.Tool.BUILD)
		&"tool_erase":
			_set_tool(Builder.Tool.ERASE)
		&"tool_link":
			_set_tool(Builder.Tool.LINK)
		&"tool_move":
			_set_tool(Builder.Tool.MOVE)
		&"structure_1", &"structure_2", &"structure_3", &"structure_4", \
		&"structure_5", &"structure_6", &"structure_7":
			builder.select_structure(STRUCTURE_KEYS[action])
		&"toggle_auto_heatmap":
			auto_heatmap = not auto_heatmap
		&"toggle_portal_links":
			show_links = not show_links
			_apply_visualization()
		&"toggle_path":
			show_path = not show_path
			_apply_visualization()
		&"view_zoom_in":
			view.change_zoom(-view.zoom_step)
		&"view_zoom_out":
			view.change_zoom(view.zoom_step)
		&"view_center":
			view.go_home()

func _on_chart_opened():
	chart_open = true
	_apply_builder_state()

func _on_chart_room_changed(room: int):
	selected_room = room
	_show_room_info()

func _on_chart_closed():
	chart_open = false
	view.active = true
	_apply_builder_state()

func _apply_visualization():
	var map_ready := action_menu.step_player.is_at_end()
	portal_links.visible = show_links and map_ready and mode == Mode.CREATION
	path_visualizer.visible = show_path and map_ready
	heatmap_visualizer.visible = map_ready
	creation_ui.visible = mode == Mode.CREATION
	action_menu.set_map_ready(map_ready)

func _set_experiment_open(open: bool):
	experiment_open = open
	experiment_screen.visible = open
	action_menu.set_experiment_open(open)
	view.input_locked = open
	_apply_builder_state()
	_apply_visualization()

func _open_experiment_run(run_info: Dictionary):
	_set_experiment_open(false)
	action_menu.show_tab(ActionMenu.Tab.ANALYSIS)
	var panel := action_menu.generator_panel
	panel.set_seed(run_info.seed)
	panel.select_generator(run_info.generator)
	panel.set_spawn_mode(run_info.spawn)
	panel.set_size_range(Vector2i(run_info.size.min, run_info.size.max))
	generate_dungeon()
	selected_room = -1
	_show_room_info()

	edit_tools.PATH_TYPE = run_info.path
	action_menu.set_path_type(run_info.path)
	edit_tools.recalculate_heatmaps(run_info.layers)
	action_menu.set_layers(run_info.layers)
	edit_tools.on_pathfinding_pressed()

func _set_tool(new_tool: Builder.Tool):
	builder.cancel_move()
	action_menu.step_player.finish()
	tool = new_tool
	builder.tool = tool
	touch_gestures.one_finger_draws = tool != Builder.Tool.SELECT
	action_menu.set_tool(tool)
	_apply_builder_state()

func _on_structure_pressed(index: int):
	builder.select_structure(index)

func _on_structure_changed(index: int):
	action_menu.set_structure(index)
	_set_tool(Builder.Tool.BUILD)

func _on_cell_hovered(cell: Vector3i):
	action_menu.set_cell(cell, _room_of(cell))

func _on_cell_changed(cell: Vector3i):
	if not action_menu.step_player.locked:
		action_menu.step_player.set_locked(true)
	var old_room := _room_of(cell)
	UGen.refresh_rooms(gridmap)
	var room := _room_of(cell)
	if auto_heatmap:
		for changed_room in {old_room: true, room: true}:
			if changed_room != -1:
				edit_tools.recalculate_room_heatmaps(changed_room)
	if selected_room in [old_room, room]:
		_show_room_info()

func _on_move_started(cell: Vector3i):
	dresser.set_entity_visible(cell, false)

func _on_move_canceled(cell: Vector3i):
	dresser.set_entity_visible(cell, true)

func _on_cell_selected(cell: Vector3i):
	selected_room = _room_of(cell)
	if selected_room != -1:
		action_menu.show_tab(ActionMenu.Tab.ANALYSIS)
	_show_room_info()
	edit_tools.show_room_chart(selected_room)

func _show_room_info():
	if selected_room == -1:
		action_menu.hide_room_info()
		return

	var counts := {}
	for cell in UGen.rooms[selected_room]:
		var item: int = gridmap.get_cell_item(cell)
		counts[item] = counts.get(item, 0) + 1

	var entry = UGen.rooms_elements_pos[selected_room].portal1_pos
	var exits = UGen.rooms_elements_pos[selected_room].exits_pos
	var entries = exits if entry in exits else [entry]

	var links := UGen.room_links()
	var arrives_from := []
	for from in links:
		if links[from] in entries and _room_of(from) != selected_room:
			arrives_from.append(_room_of(from) + 1)

	var leads_to := []
	for exit in exits:
		var destination = links.get(exit)
		if destination != null:
			leads_to.append(_room_of(destination) + 1)

	action_menu.show_room_info(selected_room + 1, {
		"tiles": UGen.rooms[selected_room].size(),
		"enemies": counts.get(UGen.NPC_ID, 0),
		"coins": counts.get(UGen.COIN_ID, 0),
		"campfires": counts.get(UGen.BANNER_ID, 0),
		"arrives_from": arrives_from,
		"leads_to": leads_to,
	})

func _apply_builder_state():
	var active := mode == Mode.CREATION and not experiment_open
	var map_ready := action_menu.step_player.is_at_end()
	builder.editing = map_ready
	if active:
		builder.process_mode = Node.PROCESS_MODE_INHERIT
		builder.set_process(true)
	else:
		builder.process_mode = Node.PROCESS_MODE_DISABLED
	if active and map_ready:
		show_selector()
	else:
		hide_selector()

func toggle_mode() -> void:
	if mode == Mode.CREATION:
		enter_play_mode()
	else:
		enter_creation_mode()

func get_cell_pos(entity):
	var world_pos = entity.global_position
	var local_pos = gridmap.to_local(world_pos)
	
	# var cell_pos = gridmap.local_to_map(local_pos)
	var cell_pos = Vector3i(0, 0, 0)
	
	if local_pos.x - int(local_pos.x) >= 0.5:
		cell_pos.x = ceil(local_pos.x)
	else:
		cell_pos.x = floor(local_pos.x)
		
	if local_pos.z - int(local_pos.z) >= 0.5:
		cell_pos.z = ceil(local_pos.z)
	else:
		cell_pos.z = floor(local_pos.z)

	return cell_pos

func enter_creation_mode():
	mode = Mode.CREATION
	_show_room(-1)
	
	victory_screen.visible = false
	
	# Coleta e separa o caminho livre antes de destruir o player
	var player = _player()
	if player and player.walked_tiles.size() > 0:
		edit_tools.split_walked_path_by_room(player.walked_tiles)
	
	# Salva vida atual antes de destruir o player
	if player:
		saved_life = player.health.life
	
	sun.visible = true

	_apply_builder_state()
	
	dresser.set_entities_active(false)
	if RESET_ON_TOGGLE_OR_DIE:
		dresser.reset_entities()
	
	edit_camera.current = true

	view.active = true

	action_menu.visible = true
	game_hud.visible = false
	_apply_visualization()

func _activate_room_portals(room_index: int):
	var room = UGen.rooms_elements_pos[room_index]

	for portal in get_tree().get_nodes_in_group("Portals"):
		# if portal.portal_cell == room.portal1_pos:
			#portal.set_active(true)

		if portal.portal_cell in room.exits_pos:
			portal.set_active(true)
			
		else:
			portal.set_active(false)

func enter_play_mode():
	mode = Mode.PLAY
	
	sun.visible = false
	
	var env = world_environment.environment

	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.05, 0.05, 0.2)
	env.ambient_light_energy = 0.2

	_apply_builder_state()
	
	dresser.set_entities_active(true)
	
	total_coins = get_tree().get_nodes_in_group("Coins").size()
	
	
	# ativa portal de saída da sala 0
	_activate_room_portals(0)

	edit_camera.current = false
	
	view.active = false

	action_menu.visible = false
	game_hud.visible = true
	_apply_visualization()
	
	var player = _player()
	if player:
		_show_room(_room_of(get_cell_pos(player)))
		player.camera.make_current()
		var lantern: Lantern = player.equipment.find_item(Lantern)
		if lantern:
			health_bar.max_value = lantern.max_fuel
			health_bar.value = lantern.fuel
		
		# Reseta contadores
		if RESET_ON_TOGGLE_OR_DIE:
			collected_coins = 0
			coins_ui.update_coin_count(0)
			player.health.life = player.health.max_life
			life_hearts.update_hearts(player.health.life)
		else:
			coins_ui.update_coin_count(collected_coins)
			
			if saved_life <= 0:
				player.health.life = player.health.max_life
			else:
				player.health.life = saved_life
			
			life_hearts.update_hearts(player.health.life)
