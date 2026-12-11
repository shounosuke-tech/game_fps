class_name CharacterScreen
extends CanvasLayer
## 対戦のキャラクターを選ぶ画面 (画面全体)。回る紹介の絵、名前と説明、体力などの棒、スキルと ULT の説明を出す。
## ＜ ＞ か下の色の札で見比べ、「決定」で選ぶ。「戻る」(Esc) なら選び直さずに閉じる。
## タイトルの対戦メニューと、通信の待合室の CharacterPicker から開く。

## 決定した (index は選んだキャラクターの番号)
signal chosen(index: int)
## 閉じた (決定でも戻るでも)
signal closed

## ほかの画面 (待合室の表示など) より手前に出す
const LAYER: int = 60
const BACKGROUND: Color = Color("0a0a12")
const CREAM: Color = Color("f4f0e0")
const YELLOW: Color = Color("f2c14e")
const DIM: Color = Color("7a70a0")
const SHADE: Color = Color("2b2440")
const MID: Color = Color("544a78")
## 紹介の絵の位置と大きさ
const PORTRAIT_RECT: Rect2i = Rect2i(8, 16, 100, 108)
## 体力などの棒の始まり (左上) と、1行の高さ、棒の位置と大きさ
const STATS_AT: Vector2i = Vector2i(8, 127)
const STAT_ROW: int = 12
const STAT_LABEL_WIDTH: int = 32
const STAT_BAR_SIZE: Vector2i = Vector2i(38, 4)
## 右の欄 (名前、説明、技) の左上と幅
const INFO_AT: Vector2i = Vector2i(116, 14)
const INFO_WIDTH: int = 196
## 技の説明の行数 (これより長い文は切る)
const DESCRIPTION_LINES: int = 3
## 折り返す文の1行の高さ (ドット)
const LINE_HEIGHT: int = 13
## 下の行 (切り替えと決定) の高さの位置
const BOTTOM_Y: int = 164
const TILE_SIZE: Vector2i = Vector2i(14, 12)

var characters: Array[CharacterSettings] = []
## 見ているキャラクター
var index: int = 0
var portrait: CharacterPortrait
var decide_button: Button
var back_button: Button
var previous_button: Button
var next_button: Button
var tiles: Array[Button] = []
var _root: Control
var _frame: Panel
var _name_label: Label
var _count_label: Label
var _role_label: Label
var _stat_bars: Array[ColorRect] = []
var _stat_values: Array[Label] = []
var _skill_title: Label
var _skill_info: Label
var _skill_text: Label
var _ult_title: Label
var _ult_info: Label
var _ult_text: Label
## 棒の長さを決める、一覧の中のいちばん大きい値 (体力、速さ、回復)
var _stat_tops: Array[float] = [1.0, 1.0, 1.0]
## 折り返す文 (字の高さが分かってから、行の間を詰める)
var _wrapped_labels: Array[Label] = []


func _init(list: Array[CharacterSettings], selected: int) -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	characters = list
	index = clampi(selected, 0, maxi(characters.size() - 1, 0))
	for character: CharacterSettings in characters:
		_stat_tops[0] = maxf(_stat_tops[0], character.max_health)
		_stat_tops[1] = maxf(_stat_tops[1], character.speed_multiplier)
		_stat_tops[2] = maxf(_stat_tops[2], character.regen_rate_multiplier)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = PauseMenu.make_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = BACKGROUND
	_root.add_child(dim)
	var heading: Label = _label(Vector2i(8, 1), 200, YELLOW)
	heading.text = tr("CHAR_SCREEN")
	_build_portrait()
	_build_stats()
	_build_info()
	_build_bottom()
	_refresh()


func _ready() -> void:
	# 字の高さに合わせて、1行を LINE_HEIGHT に詰める。
	for label: Label in _wrapped_labels:
		label.add_theme_constant_override("line_spacing", LINE_HEIGHT - _line_height(label))
	decide_button.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("ui_left"):
		get_viewport().set_input_as_handled()
		step(-1)
	elif event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		step(1)


## 前後のキャラクターを見る (端から反対の端へ回る)。
func step(amount: int) -> void:
	if characters.is_empty():
		return
	show_index(posmod(index + amount, characters.size()))


## i 番目のキャラクターを見る。
func show_index(i: int) -> void:
	index = clampi(i, 0, characters.size() - 1)
	_refresh()


## 見ているキャラクターに決めて閉じる。
func decide() -> void:
	chosen.emit(index)
	close()


func close() -> void:
	closed.emit()
	queue_free()


## 技の説明 (技がなければ空)。
func description_of(ability: AbilitySettings) -> String:
	return ability.description() if ability else ""


func _build_portrait() -> void:
	_frame = Panel.new()
	_frame.position = PORTRAIT_RECT.position - Vector2i.ONE
	_frame.size = PORTRAIT_RECT.size + Vector2i(2, 2)
	_root.add_child(_frame)
	portrait = CharacterPortrait.new()
	portrait.position = PORTRAIT_RECT.position
	portrait.size = PORTRAIT_RECT.size
	_root.add_child(portrait)


func _build_stats() -> void:
	for row: int in 3:
		var y: int = STATS_AT.y + row * STAT_ROW
		var heading: Label = _label(Vector2i(STATS_AT.x, y), STAT_LABEL_WIDTH, DIM)
		heading.text = tr(["STAT_HEALTH", "STAT_SPEED", "STAT_REGEN"][row])
		var at: Vector2i = Vector2i(STATS_AT.x + STAT_LABEL_WIDTH, y + 5)
		var back: ColorRect = ColorRect.new()
		back.position = at
		back.size = STAT_BAR_SIZE
		back.color = SHADE
		_root.add_child(back)
		var bar: ColorRect = ColorRect.new()
		bar.position = at
		bar.size = STAT_BAR_SIZE
		_root.add_child(bar)
		_stat_bars.append(bar)
		var value: Label = _label(Vector2i(at.x + STAT_BAR_SIZE.x + 2, y), PORTRAIT_RECT.end.x - at.x - STAT_BAR_SIZE.x - 2, CREAM)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_stat_values.append(value)


func _build_info() -> void:
	var y: int = INFO_AT.y
	_name_label = _label(Vector2i(INFO_AT.x, y), INFO_WIDTH, YELLOW)
	_count_label = _label(Vector2i(INFO_AT.x, y), INFO_WIDTH, DIM)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	y += 13
	_role_label = _wrapped(Vector2i(INFO_AT.x, y), 2, CREAM)
	y += 2 * LINE_HEIGHT
	var line: ColorRect = ColorRect.new()
	line.position = Vector2i(INFO_AT.x, y)
	line.size = Vector2i(INFO_WIDTH, 1)
	line.color = MID
	_root.add_child(line)
	y += 3
	_skill_title = _label(Vector2i(INFO_AT.x, y), INFO_WIDTH, YELLOW)
	_skill_info = _label(Vector2i(INFO_AT.x, y), INFO_WIDTH, DIM)
	_skill_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	y += 13
	_skill_text = _wrapped(Vector2i(INFO_AT.x, y), DESCRIPTION_LINES, CREAM)
	y += DESCRIPTION_LINES * LINE_HEIGHT + 2
	_ult_title = _label(Vector2i(INFO_AT.x, y), INFO_WIDTH, YELLOW)
	_ult_info = _label(Vector2i(INFO_AT.x, y), INFO_WIDTH, DIM)
	_ult_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	y += 13
	_ult_text = _wrapped(Vector2i(INFO_AT.x, y), DESCRIPTION_LINES, CREAM)


func _build_bottom() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.position = Vector2i(8, BOTTOM_Y)
	row.add_theme_constant_override("separation", 2)
	_root.add_child(row)
	previous_button = Button.new()
	previous_button.text = "<"
	previous_button.pressed.connect(step.bind(-1))
	row.add_child(previous_button)
	for i: int in characters.size():
		var tile: Button = Button.new()
		tile.custom_minimum_size = TILE_SIZE
		tile.tooltip_text = characters[i].name_key
		tile.focus_mode = Control.FOCUS_NONE
		tile.pressed.connect(show_index.bind(i))
		row.add_child(tile)
		tiles.append(tile)
	next_button = Button.new()
	next_button.text = ">"
	next_button.pressed.connect(step.bind(1))
	row.add_child(next_button)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.position = Vector2i(INFO_AT.x, BOTTOM_Y)
	buttons.size = Vector2i(INFO_WIDTH, 14)
	_root.add_child(buttons)
	back_button = Button.new()
	back_button.text = "TITLE_BACK"
	back_button.pressed.connect(close)
	buttons.add_child(back_button)
	decide_button = Button.new()
	decide_button.text = "CHAR_DECIDE"
	decide_button.pressed.connect(decide)
	buttons.add_child(decide_button)


func _label(at: Vector2i, width: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.position = at
	label.size = Vector2i(width, 12)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override("font_color", color)
	_root.add_child(label)
	return label


## 右の欄の幅で折り返す文。lines 行を超える分は出さない。
func _wrapped(at: Vector2i, lines: int, color: Color) -> Label:
	var label: Label = _label(at, INFO_WIDTH, color)
	label.size.y = lines * LINE_HEIGHT
	_wrapped_labels.append(label)
	label.clip_text = true
	label.max_lines_visible = lines
	# 日本語は単語の間に空白がないので、どこでも折り返す。
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if TranslationServer.get_locale().begins_with("ja") else TextServer.AUTOWRAP_WORD_SMART
	return label


## label の字の、詰めていない1行の高さ。
static func _line_height(label: Label) -> int:
	var font: Font = label.get_theme_font("font")
	return ceili(font.get_height(label.get_theme_font_size("font_size"))) if font else LINE_HEIGHT


## 差し色 (光る所) の明るい色。
static func accent_color(character: CharacterSettings) -> Color:
	var ramp: Array = ToonPalette.RAMPS.get(character.accent_ramp, ToonPalette.RAMPS["glow_yellow"])
	return Color(ramp[0])


func _refresh() -> void:
	if characters.is_empty():
		return
	var character: CharacterSettings = characters[index]
	var accent: Color = accent_color(character)
	portrait.show_character(character)
	var frame: StyleBoxFlat = StyleBoxFlat.new()
	frame.bg_color = accent.darkened(0.8)
	frame.border_color = accent
	frame.set_border_width_all(1)
	frame.anti_aliasing = false
	_frame.add_theme_stylebox_override("panel", frame)
	_name_label.text = tr(character.name_key)
	_count_label.text = "%d / %d" % [index + 1, characters.size()]
	_role_label.text = tr(character.role_key)
	var values: Array[float] = [character.max_health, character.speed_multiplier, character.regen_rate_multiplier]
	var texts: Array[String] = [str(character.max_health), "%d%%" % roundi(character.speed_multiplier * 100.0), "%d%%" % roundi(character.regen_rate_multiplier * 100.0)]
	for row: int in 3:
		_stat_bars[row].size.x = maxf(roundf(STAT_BAR_SIZE.x * values[row] / _stat_tops[row]), 1.0)
		_stat_bars[row].color = accent
		_stat_values[row].text = texts[row]
	_skill_title.text = "%s %s" % [UserSettings.describe(UserSettings.event_of(&"skill")), tr(character.skill.name_key) if character.skill else ""]
	_skill_info.text = tr("CHAR_SKILL_COOLDOWN").format({"seconds": AbilitySettings.number_text(character.skill.cooldown)}) if character.skill else ""
	_skill_text.text = description_of(character.skill)
	_ult_title.text = "%s %s" % [UserSettings.describe(UserSettings.event_of(&"ult")), tr(character.ult.name_key) if character.ult else ""]
	_ult_info.text = tr("CHAR_ULT_TAG")
	_ult_text.text = description_of(character.ult)
	for i: int in tiles.size():
		var tile_accent: Color = accent_color(characters[i])
		for state: String in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = StyleBoxFlat.new()
			box.bg_color = tile_accent if i == index else tile_accent.darkened(0.6)
			box.border_color = CREAM if i == index else (tile_accent if state == "hover" else SHADE)
			box.set_border_width_all(1)
			box.anti_aliasing = false
			tiles[i].add_theme_stylebox_override(state, box)
