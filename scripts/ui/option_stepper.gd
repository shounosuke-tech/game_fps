class_name OptionStepper
extends HBoxContainer
## 「見出し ＜ 値 ＞」で選ぶ欄。端から反対の端へ回る。値の文字は翻訳キーでも、そのままの文字でもよい。

signal changed(index: int)

const YELLOW: Color = Color("f2c14e")
const DIM: Color = Color("7a70a0")

var values: Array[String] = []
var index: int = 0
var previous_button: Button
var next_button: Button
var _value_label: Label


func _init(heading_key: String, value_width: int) -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 4)
	var heading: Label = Label.new()
	heading.text = heading_key
	heading.add_theme_color_override("font_color", DIM)
	add_child(heading)
	previous_button = Button.new()
	previous_button.text = "<"
	previous_button.pressed.connect(step.bind(-1))
	add_child(previous_button)
	_value_label = Label.new()
	_value_label.custom_minimum_size.x = value_width
	_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_value_label.add_theme_color_override("font_color", YELLOW)
	add_child(_value_label)
	next_button = Button.new()
	next_button.text = ">"
	next_button.pressed.connect(step.bind(1))
	add_child(next_button)


func setup(list: Array[String], selected: int) -> void:
	values = list
	index = clampi(selected, 0, maxi(values.size() - 1, 0))
	_refresh()


func step(amount: int) -> void:
	if values.is_empty():
		return
	index = posmod(index + amount, values.size())
	_refresh()
	changed.emit(index)


func _refresh() -> void:
	if not values.is_empty():
		_value_label.text = values[index]
