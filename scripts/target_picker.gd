extends Button

signal item_selected(index: int)

const Patient := preload("res://scripts/patient.gd")
# Visual grouping only. The scan atlas and saved landmarks keep their original order.
const COLUMNS := [
	[0, 6, 3, 8, 26, 7, 9, 10, 11, 12],
	[1, 2, 13, 14, 15, 16, 4, 17, 28, 29],
	[5, 23, 24, 25, 27, 18, 19, 20, 21, 22],
]

@onready var menu: PopupPanel = $Menu
@onready var grid: GridContainer = $Menu/Content/Grid
var choices: Array[Button] = []
var selected := Patient.BLADDER:
	set(index):
		selected = index
		text = Patient.names[index]
		if not choices.is_empty():
			choices[index].button_pressed = true
			_set_swatch(self, choices[index].get_theme_color("icon_normal_color"))


func _ready() -> void:
	var group := ButtonGroup.new()
	choices.resize(Patient.names.size())
	for row in COLUMNS[0].size():
		for column in COLUMNS:
			var index: int = column[row]
			var choice := Button.new()
			choice.text = Patient.names[index]
			choice.icon = icon
			choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
			choice.custom_minimum_size = Vector2(238, 42)
			choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			choice.toggle_mode = true
			choice.button_group = group
			choice.pressed.connect(_choose.bind(index))
			grid.add_child(choice)
			choices[index] = choice
	pressed.connect(func():
		menu.popup_centered()
		choices[selected].grab_focus()
	)
	$Menu/Content/Header/Close.pressed.connect(menu.hide)


func set_palette(palette: PackedVector3Array) -> void:
	for i in choices.size():
		var c := palette[i]
		_set_swatch(choices[i], Color(c.x, c.y, c.z).lightened(0.12))
	choices[selected].button_pressed = true
	_set_swatch(self, choices[selected].get_theme_color("icon_normal_color"))


func _set_swatch(button: Button, swatch: Color) -> void:
	for state in ["icon_normal_color", "icon_pressed_color", "icon_hover_color", "icon_hover_pressed_color"]:
		button.add_theme_color_override(state, swatch)


func _choose(index: int) -> void:
	selected = index
	menu.hide()
	item_selected.emit(index)
