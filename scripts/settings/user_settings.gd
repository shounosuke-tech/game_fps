class_name UserSettings
extends RefCounted
## プレイヤーが変えられる設定（キーの割り当て、マウス感度、銃を持つ手、音楽と効果音の音量）。PC に保存し、次の起動でも使う。
## 調整用の基本値 (config/*.tres) とは別のもの。マウス感度は基本値に掛ける倍率として持つ。

const DEFAULT_PATH: String = "user://settings.cfg"
## 割り当てを変えられる操作。並びは設定画面の並びになる。pause (Esc) は固定する。
const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_forward_alt", &"move_back", &"move_left", &"move_right", &"sprint",
	&"jump", &"jump_alt", &"crouch", &"shoot", &"aim", &"reload",
	&"lean_left", &"lean_right", &"interact", &"weapon_1", &"weapon_2", &"holster",
]
const FIXED_KEYS: Array[Key] = [KEY_ESCAPE]
## 割り当てられるマウスボタン (ホイールの回転は WHEEL_BUTTONS)。
const MOUSE_BUTTONS: Array[MouseButton] = [
	MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE,
	MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2,
]
## ホイールの回転。押しっぱなしにできないので、1目盛りごとに1回だけ入る操作にだけ割り当てられる。
const WHEEL_BUTTONS: Array[MouseButton] = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
const WHEEL_ACTIONS: Array[StringName] = [&"move_forward_alt", &"jump_alt"]
const MOUSE_SCALE_MIN: float = 0.1
const MOUSE_SCALE_MAX: float = 3.0
const MOUSE_SCALE_STEP: float = 0.1
## 音量の刻み (0〜1 を 10 段階)
const VOLUME_STEP: float = 0.1
const MUSIC_BUS: StringName = &"Music"
const SFX_BUS: StringName = &"SFX"
## どの機器からの入力も受け付ける、という意味のデバイス番号。
const ALL_DEVICES: int = -1

## 保存先。テストでは別の場所にする。
static var path: String = DEFAULT_PATH
## マウス感度の倍率。1.0 で基本値のまま。
static var mouse_scale: float = 1.0
## のぞき込んでいる間に、さらに掛ける感度の倍率。1.0 なら、拡大した分だけ遅くなるだけ
static var ads_mouse_scale: float = 1.0
## 銃を左手で持つなら true (手元の絵を左右反転する)。初期は右手
static var left_handed: bool = false
## 音楽と効果音の音量 (0: 消す、1: そのまま)
static var music_volume: float = 1.0
static var sfx_volume: float = 1.0
## 対戦で使うキャラクター (config/versus_settings.tres の characters の番号)。キー設定の「初期設定に戻す」では変えない
static var versus_character: int = 0
## 対戦で選んだマップ (versus_settings の maps の番号) と、ボットの数 (0〜7)
static var versus_map: int = 0
static var versus_bots: int = 7

static var _defaults: Dictionary[StringName, InputEvent] = {}
static var _loaded: bool = false


## 起動後に一度だけ読み込む。2回目以降は何もしない。
static func ensure_loaded() -> void:
	if not _loaded:
		load_settings()


## 保存した設定を読み、Input Map に反映する。保存がなければ初期設定のまま。
static func load_settings() -> void:
	_remember_defaults()
	_loaded = true
	_apply_defaults()
	var file: ConfigFile = ConfigFile.new()
	if file.load(path) != OK:
		apply_volumes()
		return
	mouse_scale = _clamp_scale(float(file.get_value("mouse", "scale", 1.0)))
	ads_mouse_scale = _clamp_scale(float(file.get_value("mouse", "ads_scale", 1.0)))
	left_handed = bool(file.get_value("view", "left_handed", false))
	music_volume = _clamp_volume(float(file.get_value("sound", "music", 1.0)))
	sfx_volume = _clamp_volume(float(file.get_value("sound", "sfx", 1.0)))
	apply_volumes()
	versus_character = maxi(int(file.get_value("versus", "character", 0)), 0)
	versus_map = maxi(int(file.get_value("versus", "map", 0)), 0)
	versus_bots = clampi(int(file.get_value("versus", "bots", 7)), 0, 7)
	for action: StringName in ACTIONS:
		var text: String = str(file.get_value("keys", action, ""))
		if text == "none":
			_set_event(action, null)
			continue
		var event: InputEvent = _decode(text)
		if event and can_bind(event, action):
			_set_event(action, event)


static func save_settings() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("mouse", "scale", mouse_scale)
	file.set_value("mouse", "ads_scale", ads_mouse_scale)
	file.set_value("view", "left_handed", left_handed)
	file.set_value("sound", "music", music_volume)
	file.set_value("sound", "sfx", sfx_volume)
	file.set_value("versus", "character", versus_character)
	file.set_value("versus", "map", versus_map)
	file.set_value("versus", "bots", versus_bots)
	for action: StringName in ACTIONS:
		file.set_value("keys", action, _encode(event_of(action)))
	file.save(path)


## 割り当てを変えて保存する。別の操作が同じ入力を使っていたら、その操作に元の入力を渡して入れ替える。
## 入れ替えた操作の名前を返す。なければ空。
static func bind(action: StringName, event: InputEvent) -> StringName:
	var wanted: InputEvent = normalize(event)
	var previous: InputEvent = event_of(action)
	var swapped: StringName = &""
	for other: StringName in ACTIONS:
		if other != action and same_input(event_of(other), wanted):
			# 元の入力をその操作に割り当てられなければ (ホイールなど)、その操作は割り当てなしにする。
			_set_event(other, previous if previous and can_bind(previous, other) else null)
			swapped = other
	_set_event(action, wanted)
	save_settings()
	return swapped


static func reset_to_defaults() -> void:
	_remember_defaults()
	_apply_defaults()
	mouse_scale = 1.0
	ads_mouse_scale = 1.0
	left_handed = false
	music_volume = 1.0
	sfx_volume = 1.0
	apply_volumes()
	save_settings()


static func set_music_volume(value: float) -> void:
	music_volume = _clamp_volume(value)
	apply_volumes()
	save_settings()


static func set_sfx_volume(value: float) -> void:
	sfx_volume = _clamp_volume(value)
	apply_volumes()
	save_settings()


## 音量を音の通り道 (バス) に反映する。0 なら消す。
static func apply_volumes() -> void:
	for pair: Array in [[MUSIC_BUS, music_volume], [SFX_BUS, sfx_volume]]:
		var index: int = AudioServer.get_bus_index(pair[0])
		if index < 0:
			continue
		AudioServer.set_bus_mute(index, pair[1] <= 0.001)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(pair[1], 0.001)))


static func _clamp_volume(value: float) -> float:
	return snappedf(clampf(value, 0.0, 1.0), VOLUME_STEP)


static func set_left_handed(value: bool) -> void:
	left_handed = value
	save_settings()


static func set_versus_character(index: int) -> void:
	versus_character = maxi(index, 0)
	save_settings()


static func set_versus_map(index: int) -> void:
	versus_map = maxi(index, 0)
	save_settings()


static func set_versus_bots(count: int) -> void:
	versus_bots = clampi(count, 0, 7)
	save_settings()


static func set_mouse_scale(value: float) -> void:
	mouse_scale = _clamp_scale(value)
	save_settings()


static func set_ads_mouse_scale(value: float) -> void:
	ads_mouse_scale = _clamp_scale(value)
	save_settings()


## 割り当てに使える入力なら true。Esc は使えない。ホイールの回転は WHEEL_ACTIONS にだけ使える。
## action を省くと、どの操作にも使える入力かを調べる。
static func can_bind(event: InputEvent, action: StringName = &"") -> bool:
	var key: InputEventKey = event as InputEventKey
	if key:
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return code != KEY_NONE and code not in FIXED_KEYS
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button == null:
		return false
	if button.button_index in WHEEL_BUTTONS:
		return action in WHEEL_ACTIONS
	return button.button_index in MOUSE_BUTTONS


## 押されたキーやボタンから、割り当てに使う形 (キーは物理位置、マウスはボタン番号だけ) を作る。
static func normalize(event: InputEvent) -> InputEvent:
	var key: InputEventKey = event as InputEventKey
	if key:
		var clean: InputEventKey = InputEventKey.new()
		clean.device = ALL_DEVICES
		clean.physical_keycode = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return clean
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button:
		var clean_button: InputEventMouseButton = InputEventMouseButton.new()
		clean_button.device = ALL_DEVICES
		clean_button.button_index = button.button_index
		return clean_button
	return null


static func same_input(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return (a as InputEventKey).physical_keycode == (b as InputEventKey).physical_keycode
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	return false


static func event_of(action: StringName) -> InputEvent:
	var events: Array[InputEvent] = InputMap.action_get_events(action)
	return events[0] if not events.is_empty() else null


## 画面に出す入力の名前。キーは今のキーボード配列での名前、マウスは翻訳キーから。
static func describe(event: InputEvent) -> String:
	var key: InputEventKey = event as InputEventKey
	if key:
		# 画面のない環境 (自動テスト) では配列に合わせた変換ができないので、物理位置の名前を使う。
		var code: Key = key.physical_keycode
		if DisplayServer.get_name() != "headless":
			var local: Key = DisplayServer.keyboard_get_keycode_from_physical(key.physical_keycode)
			if local != KEY_NONE:
				code = local
		return OS.get_keycode_string(code)
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button:
		return TranslationServer.translate("MOUSE_BUTTON_%d" % button.button_index)
	return "-"


## 案内文に差し込むため、操作の名前と、割り当てた入力の名前の組を返す。
static func key_names() -> Dictionary:
	var names: Dictionary = {}
	for action: StringName in ACTIONS:
		names[String(action)] = describe(event_of(action))
	return names


static func _remember_defaults() -> void:
	if not _defaults.is_empty():
		return
	for action: StringName in ACTIONS:
		var event: InputEvent = event_of(action)
		_defaults[action] = normalize(event) if event else null


static func _apply_defaults() -> void:
	for action: StringName in ACTIONS:
		_set_event(action, _defaults[action])


## event が null なら、割り当てなしにする。
static func _set_event(action: StringName, event: InputEvent) -> void:
	InputMap.action_erase_events(action)
	if event:
		InputMap.action_add_event(action, event)


static func _clamp_scale(value: float) -> float:
	return clampf(snappedf(value, MOUSE_SCALE_STEP), MOUSE_SCALE_MIN, MOUSE_SCALE_MAX)


static func _encode(event: InputEvent) -> String:
	if event == null:
		return "none"
	if event is InputEventKey:
		return "key:%d" % (event as InputEventKey).physical_keycode
	if event is InputEventMouseButton:
		return "mouse:%d" % (event as InputEventMouseButton).button_index
	return ""


static func _decode(text: String) -> InputEvent:
	var parts: PackedStringArray = text.split(":")
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	if parts[0] == "key":
		var key: InputEventKey = InputEventKey.new()
		key.device = ALL_DEVICES
		key.physical_keycode = parts[1].to_int() as Key
		return key
	if parts[0] == "mouse":
		var button: InputEventMouseButton = InputEventMouseButton.new()
		button.device = ALL_DEVICES
		button.button_index = parts[1].to_int() as MouseButton
		return button
	return null
