class_name PauseMenu
extends CanvasLayer
## 一時停止中のメニュー。「再開」と「キー設定」のページがある。
## キー設定では、操作の割り当てとマウス感度を変えられる。入力は main.gd から handle_input で受け取る。

signal resume_requested
## 「タイトルへ戻る」を押したとき
signal quit_requested

const DARK: Color = Color("0a0a12")
const SHADE: Color = Color("2b2440")
const MID: Color = Color("544a78")
const CREAM: Color = Color("f4f0e0")
const YELLOW: Color = Color("f2c14e")
const FONT_SIZE: int = 12
const KEY_BUTTON_WIDTH: int = 84
## キーの表を見せる高さ (ドット)。入りきらない分は、ホイールやスクロールバーで送る
const KEYS_HEIGHT: int = 112

## 割り当てを待っている操作。待っていなければ空。
var waiting_action: StringName = &""

var _key_buttons: Dictionary[StringName, Button] = {}
var _main_page: VBoxContainer
var _keys_page: VBoxContainer
var _resume_button: Button
var _settings_button: Button
var _mouse_value: Label
var _ads_mouse_value: Label
## 銃を持つ手 (右、左) を切り替えるボタン
var _hand_button: Button
## 音量の値の表示。"music" と "sfx"
var _volume_values: Dictionary[String, Label] = {}
var _message: Label


func _ready() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = make_theme()
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(DARK, 0.85)
	root.add_child(dim)
	_main_page = _build_main_page()
	root.add_child(_main_page)
	_keys_page = _build_keys_page()
	root.add_child(_keys_page)
	_show_page(_main_page)


func open() -> void:
	visible = true
	_show_page(_main_page)


func close() -> void:
	waiting_action = &""
	visible = false


func is_on_keys_page() -> bool:
	return _keys_page.visible


## 一時停止中の入力を先に受け取る。使ったら true を返す。
## 割り当て待ちの間は、キーとマウスボタンをすべてここで使い、メニューのボタンに届かないようにする。
func handle_input(event: InputEvent) -> bool:
	if waiting_action != &"":
		if not (event is InputEventKey or event is InputEventMouseButton):
			return false
		if event.is_pressed() and not event.is_echo():
			_capture(event)
		return true
	if event.is_action_pressed("pause") and _keys_page.visible:
		_show_page(_main_page)
		return true
	return false


## 操作の割り当てを待ち始める。設定画面のボタンを押したときと、テストで使う。
func start_waiting(action: StringName) -> void:
	waiting_action = action
	_message.text = tr("SETTINGS_WAITING")
	_refresh()


func show_keys_page() -> void:
	_show_page(_keys_page)


func _capture(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key and (key.physical_keycode == KEY_ESCAPE or key.keycode == KEY_ESCAPE):
		waiting_action = &""
		_message.text = ""
		_refresh()
		return
	if not UserSettings.can_bind(event, waiting_action):
		return
	var action: StringName = waiting_action
	waiting_action = &""
	var swapped: StringName = UserSettings.bind(action, event)
	_message.text = "" if swapped == &"" else tr("SETTINGS_SWAPPED").format({"action": tr(_action_key(swapped))})
	_refresh()


func _show_page(page: Control) -> void:
	waiting_action = &""
	_main_page.visible = page == _main_page
	_keys_page.visible = page == _keys_page
	_message.text = ""
	_refresh()
	if page == _main_page:
		_resume_button.grab_focus.call_deferred()


func _refresh() -> void:
	for action: StringName in _key_buttons:
		var button: Button = _key_buttons[action]
		if action == waiting_action:
			button.text = tr("SETTINGS_PRESS")
			button.add_theme_color_override("font_color", YELLOW)
		else:
			button.text = UserSettings.describe(UserSettings.event_of(action))
			button.remove_theme_color_override("font_color")
	_mouse_value.text = "%d%%" % roundi(UserSettings.mouse_scale * 100.0)
	_ads_mouse_value.text = "%d%%" % roundi(UserSettings.ads_mouse_scale * 100.0)
	_hand_button.text = tr("SETTINGS_HAND_LEFT" if UserSettings.left_handed else "SETTINGS_HAND_RIGHT")
	if _volume_values.has("music"):
		_volume_values["music"].text = "%d%%" % roundi(UserSettings.music_volume * 100.0)
		_volume_values["sfx"].text = "%d%%" % roundi(UserSettings.sfx_volume * 100.0)


func _build_main_page() -> VBoxContainer:
	var page: VBoxContainer = _page()
	page.add_child(_label("PAUSE_TITLE", true))
	_resume_button = _button("PAUSE_RESUME")
	_resume_button.pressed.connect(resume_requested.emit)
	page.add_child(_resume_button)
	_settings_button = _button("PAUSE_SETTINGS")
	_settings_button.pressed.connect(show_keys_page)
	page.add_child(_settings_button)
	var quit_button: Button = _button("PAUSE_QUIT")
	quit_button.pressed.connect(quit_requested.emit)
	page.add_child(quit_button)
	for button: Button in [_resume_button, _settings_button, quit_button]:
		button.custom_minimum_size.x = 120
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return page


func _build_keys_page() -> VBoxContainer:
	var page: VBoxContainer = _page()
	page.add_child(_label("SETTINGS_TITLE", true))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 1)
	for action: StringName in UserSettings.ACTIONS:
		grid.add_child(_label(_action_key(action)))
		var button: Button = Button.new()
		button.custom_minimum_size.x = KEY_BUTTON_WIDTH
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.pressed.connect(start_waiting.bind(action))
		_key_buttons[action] = button
		grid.add_child(button)
	# 操作が増えて画面に入りきらないので、表は決めた高さで切り、送って見る。
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size.y = KEYS_HEIGHT
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scroll.follow_focus = true
	scroll.add_child(grid)
	page.add_child(scroll)

	# マウス感度は、キーの表の空いた最後の欄に置く。
	# その次に、のぞき込んでいる間の感度 (普段の感度に重ねる倍率)。
	for ads: bool in [false, true]:
		grid.add_child(_label("SETTINGS_ADS_MOUSE" if ads else "SETTINGS_MOUSE"))
		var mouse_row: HBoxContainer = _row()
		var slower: Button = _plain_button("<")
		slower.pressed.connect(_change_mouse_scale.bind(ads, -UserSettings.MOUSE_SCALE_STEP))
		mouse_row.add_child(slower)
		var value: Label = Label.new()
		value.custom_minimum_size.x = 36
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		mouse_row.add_child(value)
		if ads:
			_ads_mouse_value = value
		else:
			_mouse_value = value
		var faster: Button = _plain_button(">")
		faster.pressed.connect(_change_mouse_scale.bind(ads, UserSettings.MOUSE_SCALE_STEP))
		mouse_row.add_child(faster)
		grid.add_child(mouse_row)

	# 銃を持つ手。押すたびに右と左が入れ替わる。
	grid.add_child(_label("SETTINGS_HAND"))
	_hand_button = Button.new()
	_hand_button.custom_minimum_size.x = KEY_BUTTON_WIDTH
	_hand_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_hand_button.pressed.connect(func() -> void:
		UserSettings.set_left_handed(not UserSettings.left_handed)
		_refresh()
	)
	grid.add_child(_hand_button)

	# 音楽と効果音の音量。0% で消える。
	for kind: String in ["music", "sfx"]:
		grid.add_child(_label("SETTINGS_MUSIC" if kind == "music" else "SETTINGS_SFX"))
		var volume_row: HBoxContainer = _row()
		var quieter: Button = _plain_button("<")
		quieter.pressed.connect(_change_volume.bind(kind, -UserSettings.VOLUME_STEP))
		volume_row.add_child(quieter)
		var value: Label = Label.new()
		value.custom_minimum_size.x = 36
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		volume_row.add_child(value)
		_volume_values[kind] = value
		var louder: Button = _plain_button(">")
		louder.pressed.connect(_change_volume.bind(kind, UserSettings.VOLUME_STEP))
		volume_row.add_child(louder)
		grid.add_child(volume_row)

	var bottom_row: HBoxContainer = _row()
	var reset: Button = _button("SETTINGS_RESET")
	reset.pressed.connect(_reset)
	bottom_row.add_child(reset)
	var back: Button = _button("SETTINGS_BACK")
	back.pressed.connect(_show_page.bind(_main_page))
	bottom_row.add_child(back)
	page.add_child(bottom_row)

	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_message.add_theme_color_override("font_color", YELLOW)
	_message.custom_minimum_size.y = FONT_SIZE + 2
	page.add_child(_message)
	return page


func _change_mouse_scale(ads: bool, amount: float) -> void:
	if ads:
		UserSettings.set_ads_mouse_scale(UserSettings.ads_mouse_scale + amount)
	else:
		UserSettings.set_mouse_scale(UserSettings.mouse_scale + amount)
	_refresh()


func _change_volume(kind: String, amount: float) -> void:
	if kind == "music":
		UserSettings.set_music_volume(UserSettings.music_volume + amount)
	else:
		UserSettings.set_sfx_volume(UserSettings.sfx_volume + amount)
	_refresh()


func _reset() -> void:
	UserSettings.reset_to_defaults()
	waiting_action = &""
	_message.text = ""
	_refresh()


static func _action_key(action: StringName) -> String:
	return "ACTION_" + String(action).to_upper()


func _page() -> VBoxContainer:
	var page: VBoxContainer = VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 4)
	return page


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	return row


func _label(key: String, title: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = key
	if title:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", YELLOW)
	return label


func _button(key: String) -> Button:
	var button: Button = Button.new()
	button.text = key
	return button


func _plain_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.custom_minimum_size.x = 16
	return button


## 小さな画面に合う、ドット絵向けの見た目。色はパレットから選ぶ。タイトル画面などでも使う。
static func make_theme() -> Theme:
	var theme: Theme = Theme.new()
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["MS Gothic", "Yu Gothic"])
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	theme.default_font = font
	theme.default_font_size = FONT_SIZE
	theme.set_stylebox("normal", "Button", _box(SHADE, MID))
	theme.set_stylebox("hover", "Button", _box(MID, MID))
	theme.set_stylebox("pressed", "Button", _box(MID, CREAM))
	theme.set_stylebox("disabled", "Button", _box(SHADE, SHADE))
	theme.set_stylebox("focus", "Button", _box(Color.TRANSPARENT, CREAM))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "Button", CREAM)
	theme.set_color("font_color", "Label", CREAM)
	theme.set_stylebox("scroll", "VScrollBar", _box(SHADE, SHADE))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", _box(MID, MID))
	return theme


static func _box(fill: Color, border: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.draw_center = fill.a > 0.0
	box.border_color = border
	box.set_border_width_all(1)
	box.anti_aliasing = false
	box.content_margin_left = 4
	box.content_margin_right = 4
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	return box
