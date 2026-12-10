class_name Title
extends Control
## タイトル画面。1人用か対戦かを選ぶ。

const SCENE_PATH: String = "res://scenes/title.tscn"
const SINGLE_SCENE_PATH: String = "res://scenes/main.tscn"
const VERSUS_SCENE_PATH: String = "res://scenes/versus/versus_main.tscn"
const YELLOW: Color = Color("f2c14e")
const BUTTON_WIDTH: int = 140

var single_button: Button
var versus_button: Button


## どの画面からでも、タイトル画面へ戻る。
static func go_to(tree: SceneTree) -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tree.change_scene_to_file.call_deferred(SCENE_PATH)


func _ready() -> void:
	UserSettings.ensure_loaded()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = PauseMenu.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var background: ColorRect = ColorRect.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.color = Color("0a0a12")
	add_child(background)
	var page: VBoxContainer = VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 6)
	add_child(page)
	var name_label: Label = Label.new()
	name_label.text = "TITLE_NAME"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", YELLOW)
	page.add_child(name_label)
	single_button = _button(page, "TITLE_SINGLE")
	single_button.pressed.connect(_start.bind(SINGLE_SCENE_PATH))
	versus_button = _button(page, "TITLE_VERSUS")
	versus_button.pressed.connect(_start.bind(VERSUS_SCENE_PATH))
	var quit_button: Button = _button(page, "TITLE_QUIT")
	quit_button.pressed.connect(get_tree().quit)
	single_button.grab_focus.call_deferred()


func _button(page: VBoxContainer, key: String) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.custom_minimum_size.x = BUTTON_WIDTH
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(button)
	return button


func _start(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)
