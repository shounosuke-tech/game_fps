class_name CharacterPicker
extends VBoxContainer
## 対戦のキャラクターを選ぶ欄。「＜ 名前 ＞」で切り替え、説明、体力と速さ、スキルと ULT の名前を出す。
## 選んだ番号は設定 (UserSettings.versus_character) に保存する。タイトルの対戦メニューと、通信の待合室で使う。

## 選び直したとき
signal changed(index: int)

const CREAM: Color = Color("f4f0e0")
const YELLOW: Color = Color("f2c14e")
const DIM: Color = Color("7a70a0")
const NAME_WIDTH: int = 110

var characters: Array[CharacterSettings] = []
var index: int = 0
var previous_button: Button
var next_button: Button
var _name_label: Label
var _role_label: Label
var _stats_label: Label
var _abilities_label: Label


func _init() -> void:
	add_theme_constant_override("separation", 0)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	add_child(row)
	var heading: Label = Label.new()
	heading.text = "CHAR_PICK"
	heading.add_theme_color_override("font_color", DIM)
	row.add_child(heading)
	previous_button = Button.new()
	previous_button.text = "<"
	previous_button.pressed.connect(step.bind(-1))
	row.add_child(previous_button)
	_name_label = Label.new()
	_name_label.custom_minimum_size.x = NAME_WIDTH
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.add_theme_color_override("font_color", YELLOW)
	row.add_child(_name_label)
	next_button = Button.new()
	next_button.text = ">"
	next_button.pressed.connect(step.bind(1))
	row.add_child(next_button)
	_role_label = _line(CREAM)
	_stats_label = _line(DIM)
	_abilities_label = _line(YELLOW)


## 選べるキャラクターの一覧を入れ、保存した選択を表示する。
func setup(list: Array[CharacterSettings]) -> void:
	characters = list
	index = clampi(UserSettings.versus_character, 0, maxi(characters.size() - 1, 0))
	_refresh()


## 前後のキャラクターへ切り替える (端から反対の端へ回る)。
func step(amount: int) -> void:
	if characters.is_empty():
		return
	index = posmod(index + amount, characters.size())
	UserSettings.set_versus_character(index)
	_refresh()
	changed.emit(index)


func _line(color: Color) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


func _refresh() -> void:
	if characters.is_empty():
		return
	var character: CharacterSettings = characters[index]
	_name_label.text = character.name_key
	_role_label.text = tr(character.role_key)
	_stats_label.text = tr("CHAR_STATS").format({
		"health": character.max_health,
		"speed": roundi(character.speed_multiplier * 100.0),
	})
	_abilities_label.visible = character.skill != null and character.ult != null
	if _abilities_label.visible:
		_abilities_label.text = tr("CHAR_ABILITIES").format({
			"skill_key": UserSettings.describe(UserSettings.event_of(&"skill")),
			"skill": tr(character.skill.name_key),
			"ult_key": UserSettings.describe(UserSettings.event_of(&"ult")),
			"ult": tr(character.ult.name_key),
		})
