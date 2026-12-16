extends VBoxContainer

const RATES := [0.25, 0.5, 1.0, 2.0, 8.0]
const FIELDS := [
	["crest_height", "Crest lift (m)", 6.0, 42.0, 0.5],
	["surge_height", "Surge lift (m)", 0.0, 42.0, 0.01],
	["start_distance", "Start distance (m)", 250.0, 2600.0, 25.0],
	["speed", "Propagation (m/s)", 8.0, 45.0, 1.0],
	["width", "Crest width (m)", 90.0, 260.0, 5.0],
	["leading_fraction", "Leading width (%)", 35.0, 75.0, 1.0],
	["surge_duration", "Surge hold (s)", 0.0, 90.0, 1.0],
	["recession_duration", "Recession (s)", 12.0, 180.0, 1.0],
	["heading_degrees", "Heading (° from +Z)", -180.0, 180.0, 1.0],
]

var state: OceanState
var fields: Dictionary[String, SpinBox] = {}

@onready var grid: GridContainer = $Parameters
@onready var rate: OptionButton = $Playback/Rate
@onready var trigger: Button = $EventActions/Trigger
@onready var event_reset: Button = $EventActions/ResetEvent
@onready var pause: Button = $EventActions/Pause


func configure(ocean_state: OceanState) -> void:
	state = ocean_state
	for field: Array in FIELDS:
		var property: String = field[0]
		var label := Label.new()
		label.text = field[1]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(label)
		var input := SpinBox.new()
		input.min_value = field[2]
		input.max_value = field[3]
		input.step = field[4]
		input.custom_minimum_size.x = 100.0
		input.value_changed.connect(change_parameter.bind(property))
		grid.add_child(input)
		fields[property] = input

	for speed: float in RATES:
		rate.add_item("%s×" % speed)
	rate.item_selected.connect(set_speed)
	trigger.pressed.connect(state.trigger_tsunami)
	event_reset.pressed.connect(state.reset_event)
	state.event_changed.connect(sync)
	sync()


func change_parameter(value: float, property: String) -> void:
	if state.tsunami.active:
		return
	if property == "leading_fraction":
		value /= 100.0
	state.tsunami.set(property, value)
	if property == "crest_height" and state.tsunami.surge_height > value:
		state.tsunami.surge_height = value
	sync()


func set_speed(index: int) -> void:
	state.playback_speed = RATES[index]
	rate.select(index)


func sync() -> void:
	var event: TsunamiEvent = state.tsunami
	for property: String in fields:
		var input: SpinBox = fields[property]
		input.editable = not event.active
		input.set_block_signals(true)
		if property == "surge_height":
			input.max_value = event.crest_height
		var value: float = event.get(property)
		input.set_value_no_signal(value * 100.0 if property == "leading_fraction" else value)
		input.set_block_signals(false)
	rate.select(RATES.find(state.playback_speed))
	trigger.disabled = event.active
	pause.text = "Resume" if state.paused else "Pause"
