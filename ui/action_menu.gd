extends CanvasLayer
class_name ActionMenu

signal action_pressed(action: StringName)
signal tool_pressed(tool: int)
signal structure_pressed(index: int)
signal path_type_changed(type: int)

enum Tab { GENERATION, ANALYSIS }

@onready var generator_panel: GeneratorPanel = %GeneratorPanel
@onready var step_player: StepPlayer = %StepPlayer

func _ready():
	# Isso daqui serve pra impedir que o usuário construe atrás da UI
	for panel in $Root.get_children():
		panel.add_to_group("blocking_ui")

	for button: BaseButton in find_children("*", "BaseButton", true, false):
		button.focus_mode = Control.FOCUS_NONE
		if button.has_meta("action"):
			var action: StringName = button.get_meta("action")
			button.pressed.connect(func(): action_pressed.emit(action))
		if button.has_meta("tool"):
			var button_tool: int = button.get_meta("tool")
			button.pressed.connect(func(): tool_pressed.emit(button_tool))
		if button.has_meta("structure"):
			var structure: int = button.get_meta("structure")
			button.pressed.connect(func(): structure_pressed.emit(structure))

	set_tool(0)

	generator_panel.generate_requested.connect(func(): action_pressed.emit(&"generate_dungeon"))
	for tab in Tab.values():
		%PanelTabs.get_child(tab).pressed.connect(show_tab.bind(tab))
	%PathSelect.item_selected.connect(func(index): path_type_changed.emit(%PathSelect.get_item_id(index)))

func _unhandled_input(event):
	if event is InputEventMouseButton and event.pressed:
		get_viewport().gui_release_focus()

func set_path_type(type: int):
	%PathSelect.select(%PathSelect.get_item_index(type))

func show_tab(tab: Tab):
	%PanelTabs.get_child(tab).button_pressed = true
	generator_panel.visible = tab == Tab.GENERATION
	%Analysis.visible = tab == Tab.ANALYSIS

func set_experiment_open(open: bool):
	find_button_with("action", &"toggle_experiment").button_pressed = open

func set_map_ready(map_ready: bool):
	%HeatmapDetails.visible = map_ready and not UHeat.visible_layers.is_empty()

func set_modes_locked(locked: bool):
	%Play.disabled = locked
	find_button_with("action", &"toggle_experiment").disabled = locked

func set_tool(tool: int):
	press_button_with("tool", tool)
	%Structures.visible = tool == Builder.Tool.BUILD

func set_structure(index: int):
	press_button_with("structure", index)

func set_portals_available(available: bool):
	find_button_with("action", &"show_portals_heatmaps").disabled = not available

func set_layers(layers: Array):
	find_button_with("action", &"hide_heatmaps").button_pressed = layers.is_empty()
	for action in EditTools.LAYER_ACTIONS:
		find_button_with("action", action).button_pressed = EditTools.LAYER_ACTIONS[action] in layers
	show_layer_details(layers)

func show_layer_details(layers: Array):
	if layers.is_empty():
		%HeatmapDetails.visible = false
		return

	var bipolar := UHeat.is_bipolar(layers)
	var details := {
		UHeat.ENEMIES: ["Inimigo", -UHeat.MAX_VALUE[UHeat.ENEMIES] if bipolar else UHeat.MAX_VALUE[UHeat.ENEMIES], UHeat.MAX_DISTANCE[UHeat.ENEMIES]],
		UHeat.COINS: ["Moeda", UHeat.MAX_VALUE[UHeat.COINS], UHeat.MAX_DISTANCE[UHeat.COINS]],
		UHeat.BANNERS: ["Fogueira", UHeat.MAX_VALUE[UHeat.BANNERS], UHeat.MAX_DISTANCE[UHeat.BANNERS]],
		UHeat.PORTALS: ["Portal", UHeat.MAX_VALUE[UHeat.ENTRY_PORTALS], UHeat.MAX_DISTANCE[UHeat.ENTRY_PORTALS]],
	}
	var elements := []
	for action in EditTools.LAYER_ACTIONS:
		var layer: String = EditTools.LAYER_ACTIONS[action]
		if layer in layers:
			elements.append(details[layer])

	%ScaleMin.text = "mín." if bipolar else "0"
	%ScaleMax.text = "máx."
	%Decay.text = "Soma das influências" if layers.size() > 1 else "Decaimento %s" % UHeat.decay_func_types[UHeat.decay_func_type].to_lower()

	for row in 4:
		var shown: bool = row < elements.size()
		var name_label: Label = get_node("%%Element%d" % (row + 1))
		var max_label: Label = get_node("%%Element%dMax" % (row + 1))
		var range_label: Label = get_node("%%Element%dRange" % (row + 1))
		name_label.visible = shown
		max_label.visible = shown
		range_label.visible = shown
		if shown:
			name_label.text = elements[row][0]
			max_label.text = ("%.1f" % elements[row][1]).replace(".", ",")
			range_label.text = str(elements[row][2])

	%HeatmapDetails.visible = true

func set_cell(cell: Vector3i, room: int):
	%Cell.text = "(%d, %d)" % [cell.x, cell.z]
	%RoomLabel.visible = room != -1
	%Room.visible = room != -1
	%Room.text = str(room + 1)

func show_room_info(number: int, info: Dictionary):
	%RoomInfo.visible = true
	%RoomName.text = "Sala %d" % number
	%RoomTiles.text = str(info.tiles)
	%RoomEnemies.text = str(info.enemies)
	%RoomCoins.text = str(info.coins)
	%RoomCampfires.text = str(info.campfires)
	%RoomFrom.text = room_list(info.arrives_from)
	%RoomTo.text = room_list(info.leads_to)

func hide_room_info():
	%RoomInfo.visible = false

func room_list(rooms: Array) -> String:
	if rooms.is_empty():
		return "-"
	return ", ".join(rooms.map(func(room): return "Sala %d" % room))

func press_button_with(meta: StringName, value):
	var button := find_button_with(meta, value)
	if button:
		button.button_pressed = true

func find_button_with(meta: StringName, value) -> BaseButton:
	for button: BaseButton in find_children("*", "BaseButton", true, false):
		if button.toggle_mode and button.has_meta(meta) and button.get_meta(meta) == value:
			return button
	return null
