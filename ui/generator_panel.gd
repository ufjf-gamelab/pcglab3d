extends VBoxContainer
class_name GeneratorPanel

signal generate_requested

const CARD = preload("res://ui/generator_card.tscn")
const DEFAULT_PRESET := 1
const CORRIDOR_NAMES := {
	EditTools.Corridor.SIMPLE: "Simples",
	EditTools.Corridor.CROSSED: "Cruzado",
}

@export var generators: Array[GeneratorInfo] = []
@export var corridor_images: Array[Texture2D] = []

var selected_generator: GeneratorInfo
var generator_cards: Array[GeneratorCard] = []
var corridor_cards: Array[GeneratorCard] = []
var preset_buttons: Array[Node] = []

func _ready():
	for generator in generators:
		var card: GeneratorCard = CARD.instantiate()
		%Generators.add_child(card)
		card.setup(generator.thumbnail, generator.title)
		card.pressed.connect(_on_generator_pressed.bind(generator))
		generator_cards.append(card)
	create_corridor_cards()
	preset_buttons = %Presets.get_children()
	for index in preset_buttons.size():
		preset_buttons[index].pressed.connect(_on_preset_pressed.bind(index))

	%Search.text_changed.connect(_on_search_changed)
	%RoomMin.value_changed.connect(func(value): %RoomMax.value = maxf(%RoomMax.value, value))
	%RoomMax.value_changed.connect(func(value): %RoomMin.value = minf(%RoomMin.value, value))
	%PartitionMin.value_changed.connect(func(value): %PartitionMax.value = maxf(%PartitionMax.value, value * 2))
	%PartitionMax.value_changed.connect(func(value): %PartitionMin.value = minf(%PartitionMin.value, floorf(value / 2)))
	%MapSize.value_changed.connect(_on_map_size_changed)
	for field in [%RoomMin, %RoomMax, %MapSize]:
		field.value_changed.connect(_on_size_changed)
	for field in [%PartitionMin, %PartitionMax, %StopChance, %CorridorWidth]:
		field.value_changed.connect(func(_value): %ApplyTimer.start())
	%SmartSpawn.toggled.connect(func(_on): %ApplyTimer.start())
	%SeparateRooms.toggled.connect(func(_on): %ApplyTimer.start())
	%Seed.text_changed.connect(_on_seed_changed)
	%ApplyTimer.timeout.connect(func(): generate_requested.emit())
	select_generator(generators[0].id)

func create_corridor_cards():
	var group := ButtonGroup.new()
	for type in CORRIDOR_NAMES:
		var card: GeneratorCard = CARD.instantiate()
		card.button_group = group
		%CorridorTypes.add_child(card)
		card.setup(corridor_images[type], CORRIDOR_NAMES[type])
		card.pressed.connect(func(): %ApplyTimer.start())
		corridor_cards.append(card)
	set_corridor_type(EditTools.Corridor.SIMPLE)

func select_generator(id: int):
	for index in generators.size():
		var is_selected := generators[index].id == id
		generator_cards[index].set_pressed_no_signal(is_selected)
		if is_selected:
			selected_generator = generators[index]

	%RoomSize.visible = not selected_generator.uses_map_size
	%MapSizeRow.visible = selected_generator.uses_map_size
	%PartitionRow.visible = selected_generator.id == EditTools.Generator.BSP
	%StopChanceRow.visible = selected_generator.id == EditTools.Generator.BSP
	%CorridorRow.visible = selected_generator.id == EditTools.Generator.BSP
	set_size_range(selected_generator.presets[DEFAULT_PRESET])

func set_size_range(size_range: Vector2i):
	if selected_generator.uses_map_size:
		%MapSize.value = size_range.x
	else:
		set_room_size(size_range)
	update_presets()

func get_size_range() -> Vector2i:
	if selected_generator.uses_map_size:
		return Vector2i(get_map_size(), get_map_size())
	return get_room_size()

func update_presets():
	var size_range := get_size_range()
	for index in preset_buttons.size():
		preset_buttons[index].set_pressed_no_signal(selected_generator.presets[index] == size_range)

func _on_generator_pressed(generator: GeneratorInfo):
	select_generator(generator.id)
	%ApplyTimer.start()

func _on_preset_pressed(index: int):
	set_size_range(selected_generator.presets[index])
	%ApplyTimer.start()

func _on_size_changed(_value: float):
	update_presets()
	%ApplyTimer.start()

func _on_map_size_changed(value: float):
	%MapSize.suffix = "x %d" % value
	%PartitionMin.max_value = floorf(value / 2)

func _on_seed_changed(text: String):
	if int(text) != 0:
		%ApplyTimer.start()

func cancel_pending():
	%ApplyTimer.stop()

func _on_search_changed(search_text: String):
	for index in generators.size():
		var title := generators[index].title
		generator_cards[index].visible = search_text.is_empty() or title.containsn(search_text)

func get_seed() -> int:
	return int(%Seed.text)

func set_seed(value: int):
	if get_seed() != value:
		%Seed.text = str(value)

func get_spawn_mode() -> int:
	return UGen.Spawn.SMART if %SmartSpawn.button_pressed else UGen.Spawn.RANDOM

func set_spawn_mode(mode: int):
	%SmartSpawn.button_pressed = mode == UGen.Spawn.SMART
	%RandomSpawn.button_pressed = mode == UGen.Spawn.RANDOM

func get_corridor_type() -> EditTools.Corridor:
	for type in corridor_cards.size():
		if corridor_cards[type].button_pressed:
			return type as EditTools.Corridor
	return EditTools.Corridor.SIMPLE

func set_corridor_type(type: EditTools.Corridor):
	corridor_cards[type].button_pressed = true

func are_rooms_connected() -> bool:
	return not %SeparateRooms.button_pressed

func set_rooms_connected(connected: bool):
	%SeparateRooms.button_pressed = not connected

func get_room_size() -> Vector2i:
	return Vector2i(int(%RoomMin.value), int(%RoomMax.value))

func set_room_size(room_size: Vector2i):
	%RoomMax.value = room_size.y
	%RoomMin.value = room_size.x

func get_map_size() -> int:
	return int(%MapSize.value)

func get_bsp_settings() -> Dictionary:
	return {
		"min_partition": int(%PartitionMin.value),
		"max_partition": int(%PartitionMax.value),
		"stop_chance": %StopChance.value / 100.0,
		"corridor_width": int(%CorridorWidth.value),
	}
