class_name Title
extends Control
## タイトル画面。1人用か対戦かを選ぶ。対戦では、ボットと遊ぶ、部屋を立てる、部屋に入るを選ぶ。

const SCENE_PATH: String = "res://scenes/title.tscn"
const SINGLE_SCENE_PATH: String = "res://scenes/main.tscn"
const VERSUS_SCENE_PATH: String = "res://scenes/versus/versus_main.tscn"
const VERSUS_SETTINGS_PATH: String = "res://config/versus_settings.tres"
const YELLOW: Color = Color("f2c14e")
const BUTTON_WIDTH: int = 140
const LOGO: Texture2D = preload("res://assets/sprites/logo.png")
## 対戦の選択画面で、背景を暗く塗る範囲
const VERSUS_COVER: Rect2i = Rect2i(36, 0, 248, 180)

var single_button: Button
var versus_button: Button
## 対戦の選び方
var bots_button: Button
var steam_button: Button
var host_button: Button
var join_button: Button
var address_edit: LineEdit
## 対戦で使うキャラクターを選ぶ欄
var character_picker: CharacterPicker
## 対戦のマップとボットの数
var map_picker: OptionStepper
var bots_picker: OptionStepper
## 選んでいるマップを上から見た小さな絵
var map_preview: MapPreview
## 背景の裏街
var backdrop: TitleBackdrop
var _main_page: VBoxContainer
var _versus_page: VBoxContainer


## どの画面からでも、タイトル画面へ戻る。
static func go_to(tree: SceneTree) -> void:
	tree.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tree.change_scene_to_file.call_deferred(SCENE_PATH)


func _ready() -> void:
	UserSettings.ensure_loaded()
	get_tree().paused = false
	SteamLink.start()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = PauseMenu.make_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# 背景: 夜の裏街とネオン (動く)
	backdrop = TitleBackdrop.new()
	add_child(backdrop)
	var page: VBoxContainer = _page()
	_main_page = page
	# 題名のロゴ (ドット絵)。読み上げなどのため、題名の文字は説明として持たせる。
	var logo: TextureRect = TextureRect.new()
	logo.texture = LOGO
	logo.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.tooltip_text = "TITLE_NAME"
	page.add_child(logo)
	single_button = _button(page, "TITLE_SINGLE")
	single_button.pressed.connect(_start.bind(SINGLE_SCENE_PATH))
	versus_button = _button(page, "TITLE_VERSUS")
	versus_button.pressed.connect(_show_versus.bind(true))
	var quit_button: Button = _button(page, "TITLE_QUIT")
	quit_button.pressed.connect(get_tree().quit)
	single_button.grab_focus.call_deferred()
	_build_versus_page()
	var music: MusicPlayer = MusicPlayer.new()
	music.title_screen = true
	music.name = "Music"
	add_child(music)


func _button(page: VBoxContainer, key: String) -> Button:
	var button: Button = Button.new()
	button.text = key
	button.custom_minimum_size.x = BUTTON_WIDTH
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	page.add_child(button)
	return button


func _start(path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(path)


func _page() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 6)
	add_child(page)
	return page


func _build_versus_page() -> void:
	var page: VBoxContainer = _page()
	# 欄が多いので、間を詰めて「戻る」まで画面に収める。
	page.add_theme_constant_override("separation", 3)
	_versus_page = page
	page.hide()
	var heading: Label = Label.new()
	heading.text = "TITLE_VERSUS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", YELLOW)
	page.add_child(heading)
	character_picker = CharacterPicker.new()
	var versus: VersusSettings = load(VERSUS_SETTINGS_PATH) as VersusSettings
	character_picker.setup(versus.characters)
	page.add_child(character_picker)
	var options: HBoxContainer = VersusHud.make_options_row()
	map_picker = options.get_child(0) as OptionStepper
	bots_picker = options.get_child(1) as OptionStepper
	VersusHud.fill_options(map_picker, bots_picker, versus.maps, UserSettings.versus_map, UserSettings.versus_bots)
	map_picker.changed.connect(UserSettings.set_versus_map)
	map_preview = MapPreview.new()
	map_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	map_preview.show_map(versus.maps[map_picker.index] if not versus.maps.is_empty() else null)
	map_picker.changed.connect(func(index: int) -> void: map_preview.show_map(versus.maps[index]))
	bots_picker.changed.connect(UserSettings.set_versus_bots)
	page.add_child(options)
	# 始め方のボタンを縦に並べ、その右にマップの小さな絵を置く (ボタンに重ならないように)。
	var lower: HBoxContainer = HBoxContainer.new()
	lower.alignment = BoxContainer.ALIGNMENT_CENTER
	lower.add_theme_constant_override("separation", 6)
	page.add_child(lower)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	lower.add_child(column)
	lower.add_child(map_preview)
	bots_button = _button(column, "TITLE_WITH_BOTS")
	bots_button.pressed.connect(_start_versus.bind(VersusMain.Mode.OFFLINE))
	steam_button = _button(column, "TITLE_HOST_STEAM")
	steam_button.pressed.connect(_start_versus.bind(VersusMain.Mode.HOST, VersusMain.Transport.STEAM))
	# Steam が動いていなければ押せない。
	steam_button.disabled = not SteamLink.started
	host_button = _button(column, "TITLE_HOST")
	host_button.pressed.connect(_start_versus.bind(VersusMain.Mode.HOST))
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	address_edit = LineEdit.new()
	address_edit.text = VersusMain.next_address
	address_edit.placeholder_text = "TITLE_ADDRESS"
	address_edit.custom_minimum_size.x = BUTTON_WIDTH - 50
	address_edit.text_submitted.connect(func(_text: String) -> void: _start_versus(VersusMain.Mode.CLIENT))
	row.add_child(address_edit)
	join_button = Button.new()
	join_button.text = "TITLE_JOIN"
	row.add_child(join_button)
	join_button.pressed.connect(_start_versus.bind(VersusMain.Mode.CLIENT))
	var back_button: Button = _button(page, "TITLE_BACK")
	back_button.pressed.connect(_show_versus.bind(false))


func _show_versus(show: bool) -> void:
	backdrop.cover = VERSUS_COVER if show else Rect2i()
	_main_page.visible = not show
	_versus_page.visible = show
	if show:
		bots_button.grab_focus.call_deferred()
	else:
		versus_button.grab_focus.call_deferred()


func _start_versus(mode: VersusMain.Mode, transport: VersusMain.Transport = VersusMain.Transport.DIRECT) -> void:
	VersusMain.next_mode = mode
	VersusMain.next_map = UserSettings.versus_map
	VersusMain.next_bot_count = UserSettings.versus_bots
	VersusMain.next_transport = transport
	VersusMain.next_address = address_edit.text.strip_edges()
	if VersusMain.next_address.is_empty():
		VersusMain.next_address = "127.0.0.1"
	_start(VERSUS_SCENE_PATH)
