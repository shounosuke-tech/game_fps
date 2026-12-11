class_name VersusHud
extends CanvasLayer
## 対戦の画面表示。残り時間、自分の撃破数と順位、倒した、倒されたの知らせ、試合の結果。
## 体力と弾は、プレイヤーの画面表示 (hud.gd) が出す。

signal again_requested
signal title_requested
## 部屋を立てた人が、待合室で「始める」を押した
signal start_requested
## Steam の部屋を立てた人が「招待する」を押した
signal invite_requested
## 部屋を立てた人が、待合室でマップかボットの数を選び直した
signal map_changed(index: int)
signal bots_changed(count: int)

const CREAM: Color = Color("f4f0e0")
const YELLOW: Color = Color("f2c14e")
const TEAL: Color = Color("4fb8a8")
const DARK: Color = Color("0a0a12")
const NOTICE_TIME: float = 2.5
## ミニマップを出す所 (画面の左上)
const MINIMAP_RECT: Rect2 = Rect2(4, 4, 48, 48)
## スキルと ULT の欄を出す所 (画面の下の真ん中)
const ABILITY_AT: Vector2 = Vector2(102, 148)

var time_label: Label
var score_label: Label
## 倒されたときの知らせと、復活までの残り時間
var down_label: Label
## 自分が倒したときの知らせ
var notice_label: Label
## 落ちている銃の前で、持ち替えられることを知らせる
var hint_label: Label
## 生き返った直後の守りの残り時間
var protection_label: Label
## 左上のミニマップ (自分を真ん中に、向いている向きを上にする)
var minimap: Minimap
## 下の真ん中のスキルと ULT の欄
var ability_panel: AbilityPanel
var result_panel: Control
## 通信の待合室と、つながらないときの知らせ
var lobby_panel: Control
var lobby_label: Label
var start_button: Button
var invite_button: Button
## 待合室で使うキャラクターを選ぶ欄
var character_picker: CharacterPicker
## 待合室で部屋を立てた人が選ぶ、マップとボットの数
var map_picker: OptionStepper
var bots_picker: OptionStepper
var _options_row: HBoxContainer
## 待合室の、選んでいるマップの小さな絵
var map_preview: MapPreview
var _maps: Array[VersusMapInfo] = []
var _result_rows: GridContainer
var _again_button: Button
var _notice_left: float = 0.0


func _ready() -> void:
	layer = 4
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = PauseMenu.make_theme()
	add_child(root)
	minimap = Minimap.new()
	minimap.position = MINIMAP_RECT.position
	minimap.size = MINIMAP_RECT.size
	root.add_child(minimap)
	ability_panel = AbilityPanel.new()
	ability_panel.position = ABILITY_AT
	ability_panel.hide()
	root.add_child(ability_panel)
	time_label = _label(root, Rect2(0, 3, 320, 14), HORIZONTAL_ALIGNMENT_CENTER)
	score_label = _label(root, Rect2(160, 3, 156, 14), HORIZONTAL_ALIGNMENT_RIGHT)
	down_label = _label(root, Rect2(0, 56, 320, 30), HORIZONTAL_ALIGNMENT_CENTER)
	notice_label = _label(root, Rect2(0, 112, 320, 14), HORIZONTAL_ALIGNMENT_CENTER)
	notice_label.add_theme_color_override("font_color", YELLOW)
	hint_label = _label(root, Rect2(0, 128, 320, 14), HORIZONTAL_ALIGNMENT_CENTER)
	protection_label = _label(root, Rect2(0, 18, 320, 14), HORIZONTAL_ALIGNMENT_CENTER)
	protection_label.add_theme_color_override("font_color", TEAL)
	result_panel = _build_result(root)
	result_panel.hide()
	lobby_panel = _build_lobby(root)
	lobby_panel.hide()


func _process(delta: float) -> void:
	_notice_left = maxf(_notice_left - delta, 0.0)
	notice_label.visible = _notice_left > 0.0


func show_status(time_left: float, score: int, rank: int) -> void:
	var seconds: int = ceili(time_left)
	time_label.text = "%d:%02d" % [seconds / 60, seconds % 60]
	score_label.text = tr("VERSUS_SCORE").format({"score": score, "rank": rank})


## 倒れている間の表示。倒れていなければ by_name は空で、seconds は 0 以下。
func show_down(by_name: String, seconds: float) -> void:
	if seconds <= 0.0:
		down_label.text = ""
		return
	var head: String = tr("VERSUS_DOWN") if by_name.is_empty() else tr("VERSUS_KILLED_BY").format({"name": by_name})
	down_label.text = head + "\n" + tr("VERSUS_RESPAWN").format({"sec": ceili(seconds)})


## 生き返った直後の守りの残り時間。0 なら消す。
func show_protection(seconds: float) -> void:
	protection_label.visible = seconds > 0.0
	protection_label.text = tr("VERSUS_PROTECTED").format({"s": "%.1f" % seconds})


## 持ち替えの案内。空なら消す。
func show_hint(text: String) -> void:
	hint_label.text = text


func show_notice(text: String) -> void:
	notice_label.text = text
	_notice_left = NOTICE_TIME


## 試合の結果。rows は順位の順に [順位, 名前, 撃破数, 自分か]。can_again が false なら「もう一度」を出さない。
func show_result(rows: Array[Array], can_again: bool = true) -> void:
	for child: Node in _result_rows.get_children():
		child.queue_free()
	for row: Array in rows:
		var color: Color = YELLOW if row[3] else CREAM
		for text: String in [tr("VERSUS_RANK").format({"rank": row[0]}), str(row[1]), str(row[2])]:
			var cell: Label = Label.new()
			cell.text = text
			cell.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			cell.add_theme_color_override("font_color", color)
			_result_rows.add_child(cell)
	down_label.text = ""
	notice_label.hide()
	result_panel.show()
	_again_button.visible = can_again
	if can_again:
		_again_button.grab_focus.call_deferred()


func hide_result() -> void:
	result_panel.hide()
	notice_label.show()


## 待合室や、つながらないときの知らせを出す。can_start なら「始める」、can_invite なら「招待する」、
## can_pick ならキャラクターの選択欄を出す。
func show_lobby(text: String, can_start: bool, can_invite: bool = false, can_pick: bool = false) -> void:
	lobby_label.text = text
	character_picker.visible = can_pick
	_options_row.visible = can_start
	start_button.visible = can_start
	invite_button.visible = can_invite
	lobby_panel.show()
	if can_start and not start_button.has_focus():
		start_button.grab_focus.call_deferred()


## マップとボットの数の欄に、選べる物と今の値を入れる。
func setup_match_options(maps: Array[VersusMapInfo], map_index: int, bots: int) -> void:
	fill_options(map_picker, bots_picker, maps, map_index, bots)
	_maps = maps
	_show_map_preview(map_picker.index)


func _show_map_preview(index: int) -> void:
	map_preview.show_map(_maps[index] if index < _maps.size() else null)


## 「マップ ＜ 名前 ＞　ボット ＜ 数 ＞」の行を作る (タイトルの対戦の画面でも使う)。
static func make_options_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(OptionStepper.new("MAP_PICK", 70))
	row.add_child(OptionStepper.new("BOTS_PICK", 14))
	return row


static func fill_options(map_picker: OptionStepper, bots_picker: OptionStepper, maps: Array[VersusMapInfo], map_index: int, bots: int) -> void:
	var names: Array[String] = []
	for info: VersusMapInfo in maps:
		names.append(info.name_key)
	map_picker.setup(names, map_index)
	var counts: Array[String] = []
	for count: int in 8:
		counts.append(str(count))
	bots_picker.setup(counts, bots)


func hide_lobby() -> void:
	lobby_panel.hide()


func _label(root: Control, rect: Rect2, align: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = align
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(label)
	return label


func _build_result(root: Control) -> Control:
	var panel: Control = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(panel)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(DARK, 0.85)
	panel.add_child(dim)
	var page: VBoxContainer = VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 4)
	panel.add_child(page)
	var title: Label = Label.new()
	title.text = "VERSUS_RESULT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", YELLOW)
	page.add_child(title)
	_result_rows = GridContainer.new()
	_result_rows.columns = 3
	_result_rows.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_result_rows.add_theme_constant_override("h_separation", 16)
	_result_rows.add_theme_constant_override("v_separation", 0)
	page.add_child(_result_rows)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 6)
	page.add_child(buttons)
	_again_button = Button.new()
	_again_button.text = "VERSUS_AGAIN"
	_again_button.pressed.connect(again_requested.emit)
	buttons.add_child(_again_button)
	var title_button: Button = Button.new()
	title_button.text = "VERSUS_TO_TITLE"
	title_button.pressed.connect(title_requested.emit)
	buttons.add_child(title_button)
	return panel


func _build_lobby(root: Control) -> Control:
	var panel: Control = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(panel)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = DARK
	panel.add_child(dim)
	var page: VBoxContainer = VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_theme_constant_override("separation", 3)
	panel.add_child(page)
	lobby_label = Label.new()
	lobby_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	page.add_child(lobby_label)
	character_picker = CharacterPicker.new()
	character_picker.hide()
	page.add_child(character_picker)
	# マップの小さな絵を左に、その右にマップとボットの数の欄を縦に並べる。
	_options_row = HBoxContainer.new()
	_options_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_options_row.add_theme_constant_override("separation", 6)
	map_preview = MapPreview.new()
	_options_row.add_child(map_preview)
	var pickers: VBoxContainer = VBoxContainer.new()
	pickers.alignment = BoxContainer.ALIGNMENT_CENTER
	pickers.add_theme_constant_override("separation", 2)
	_options_row.add_child(pickers)
	map_picker = OptionStepper.new("MAP_PICK", 70)
	bots_picker = OptionStepper.new("BOTS_PICK", 14)
	for picker: OptionStepper in [map_picker, bots_picker]:
		picker.alignment = BoxContainer.ALIGNMENT_BEGIN
		pickers.add_child(picker)
	map_picker.changed.connect(func(index: int) -> void:
		UserSettings.set_versus_map(index)
		_show_map_preview(index)
		map_changed.emit(index)
	)
	bots_picker.changed.connect(func(count: int) -> void:
		UserSettings.set_versus_bots(count)
		bots_changed.emit(count)
	)
	_options_row.hide()
	page.add_child(_options_row)
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 6)
	page.add_child(buttons)
	start_button = Button.new()
	start_button.text = "NET_START"
	start_button.pressed.connect(start_requested.emit)
	buttons.add_child(start_button)
	invite_button = Button.new()
	invite_button.text = "NET_INVITE"
	invite_button.pressed.connect(invite_requested.emit)
	buttons.add_child(invite_button)
	var title_button: Button = Button.new()
	title_button.text = "VERSUS_TO_TITLE"
	title_button.pressed.connect(title_requested.emit)
	buttons.add_child(title_button)
	return panel
