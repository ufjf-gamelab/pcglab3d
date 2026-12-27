extends CanvasLayer
class_name ActionMenu

signal action_pressed(action: StringName)
signal tool_pressed(tool: int)
signal structure_pressed(index: int)
signal generator_changed(id: int)

@export var palette_raise := 280.0

var palette_offsets: Vector2

func _ready():
	palette_offsets = Vector2($Root/Palette.offset_top, $Root/Palette.offset_bottom)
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

	%GeneratorSelect.item_selected.connect(func(index): generator_changed.emit(%GeneratorSelect.get_item_id(index)))
	%RoomMin.value_changed.connect(func(value): %RoomMax.value = maxf(%RoomMax.value, value))
	%RoomMax.value_changed.connect(func(value): %RoomMin.value = minf(%RoomMin.value, value))

func _unhandled_input(event):
	if event is InputEventMouseButton and event.pressed:
		get_viewport().gui_release_focus()

func get_selected_generator() -> int:
	return %GeneratorSelect.get_selected_id()

func get_spawn_mode() -> int:
	return %SpawnSelect.get_selected_id()

func get_seed() -> int:
	return int(%Seed.text)

func set_seed(value: int):
	%Seed.text = str(value)

func set_generator(id: int):
	%GeneratorSelect.select(%GeneratorSelect.get_item_index(id))

func set_spawn_mode(id: int):
	%SpawnSelect.select(%SpawnSelect.get_item_index(id))

func get_room_size() -> Vector2i:
	return Vector2i(int(%RoomMin.value), int(%RoomMax.value))

func get_map_size() -> int:
	return int(%MapSize.value)

func set_map_size_mode(enabled: bool):
	for node in [$Root/TopBar/Margin/HBox/RoomSizeLabel, %RoomMin, $Root/TopBar/Margin/HBox/RoomSizeTo, %RoomMax]:
		node.visible = not enabled
	for node in [$Root/TopBar/Margin/HBox/MapSizeLabel, %MapSize]:
		node.visible = enabled

func set_room_size(size: Vector2i):
	%RoomMax.value = size.y
	%RoomMin.value = size.x

func set_experiment_open(open: bool):
	find_button_with("action", &"show_editor").button_pressed = not open
	find_button_with("action", &"toggle_experiment").button_pressed = open

func set_modes_locked(locked: bool):
	find_button_with("action", &"show_editor").disabled = locked
	$Root/TopBar/Margin/HBox/Modes/HBox/Play.disabled = locked
	find_button_with("action", &"toggle_experiment").disabled = locked

func set_tool(tool: int):
	press_button_with("tool", tool)

func set_structure(index: int):
	press_button_with("structure", index)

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

func set_palette_visible(value: bool):
	$Root/Palette.visible = value

func set_palette_raised(raised: bool):
	var shift := palette_raise if raised else 0.0
	$Root/Palette.offset_top = palette_offsets.x - shift
	$Root/Palette.offset_bottom = palette_offsets.y - shift

func set_cell(cell: Vector3i, room: int):
	%Cell.text = "(%d, %d)" % [cell.x, cell.z]
	%Room.text = "fora das salas" if room == -1 else str(room + 1)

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
