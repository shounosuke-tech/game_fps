class_name CharacterPicker
extends VBoxContainer
## 対戦のキャラクターを選ぶ欄。「＜ 名前 ＞」で切り替え、スキルと ULT の名前を出す。
## 「紹介」で、紹介の絵と技の説明のある選ぶ画面 (CharacterScreen) を開く。
## 選んだ番号は設定 (UserSettings.versus_character) に保存する。タイトルの対戦メニューと、通信の待合室で使う。

## 選び直したとき
signal changed(index: int)

const YELLOW: Color = Color("f2c14e")
const DIM: Color = Color("7a70a0")
const NAME_WIDTH: int = 96

var characters: Array[CharacterSettings] = []
var index: int = 0
var previous_button: Button
var next_button: Button
## 選ぶ画面を開くボタンと、開いている画面
var open_button: Button
var screen: CharacterScreen
var _name_label: Label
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
	open_button = Button.new()
	open_button.text = "CHAR_OPEN"
	open_button.pressed.connect(open_screen)
	row.add_child(open_button)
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
	select(posmod(index + amount, characters.size()))


## i 番目のキャラクターに決める。
func select(i: int) -> void:
	index = i
	UserSettings.set_versus_character(index)
	_refresh()
	changed.emit(index)


## 紹介の絵と技の説明のある、選ぶ画面を開く。閉じたら「紹介」に戻る。
func open_screen() -> void:
	if characters.is_empty() or is_instance_valid(screen):
		return
	screen = CharacterScreen.new(characters, index)
	screen.chosen.connect(select)
	screen.closed.connect(func() -> void:
		if is_instance_valid(open_button) and open_button.is_visible_in_tree():
			open_button.grab_focus.call_deferred()
	)
	get_tree().root.add_child(screen)


func _exit_tree() -> void:
	if is_instance_valid(screen):
		screen.queue_free()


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
	_abilities_label.visible = character.skill != null and character.ult != null
	if _abilities_label.visible:
		_abilities_label.text = tr("CHAR_ABILITIES").format({
			"skill_key": UserSettings.describe(UserSettings.event_of(&"skill")),
			"skill": tr(character.skill.name_key),
			"ult_key": UserSettings.describe(UserSettings.event_of(&"ult")),
			"ult": tr(character.ult.name_key),
		})
