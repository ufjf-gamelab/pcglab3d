extends VBoxContainer
class_name GeneratorPanel

signal generate_requested

const CARD = preload("res://ui/generator_card.tscn")
const DEFAULT_PRESET := 1

@export var generators: Array[GeneratorInfo] = []

var selected_generator: GeneratorInfo
var generator_cards: Array[GeneratorCard] = []
var preset_buttons: Array[Node] = []

func _ready():
	for generator in generators:
		var card: GeneratorCard = CARD.instantiate()
		%Generators.add_child(card)
		card.setup(generator.thumbnail, generator.title)
		card.pressed.connect(_on_generator_pressed.bind(generator))
		generator_cards.append(card)
	preset_buttons = %Presets.get_children()
	for index in preset_buttons.size():
		preset_buttons[index].pressed.connect(_on_preset_pressed.bind(index))

	%Search.text_changed.connect(_on_search_changed)
	%RoomMin.value_changed.connect(func(value): %RoomMax.value = maxf(%RoomMax.value, value))
	%RoomMax.value_changed.connect(func(value): %RoomMin.value = minf(%RoomMin.value, value))
	for field in [%RoomMin, %RoomMax, %MapSize]:
		field.value_changed.connect(_on_size_changed)
	%SmartSpawn.toggled.connect(func(_on): %ApplyTimer.start())
	%Seed.text_changed.connect(_on_seed_changed)
	%ApplyTimer.timeout.connect(func(): generate_requested.emit())
	select_generator(generators[0].id)

func select_generator(id: int):
	for index in generators.size():
		var is_selected := generators[index].id == id
		generator_cards[index].set_pressed_no_signal(is_selected)
		if is_selected:
			selected_generator = generators[index]

	%RoomSize.visible = not selected_generator.uses_map_size
	%MapSizeRow.visible = selected_generator.uses_map_size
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

func get_room_size() -> Vector2i:
	return Vector2i(int(%RoomMin.value), int(%RoomMax.value))

func set_room_size(room_size: Vector2i):
	%RoomMax.value = room_size.y
	%RoomMin.value = room_size.x

func get_map_size() -> int:
	return int(%MapSize.value)
