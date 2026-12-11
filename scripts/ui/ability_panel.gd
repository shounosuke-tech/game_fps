class_name AbilityPanel
extends Control
## 対戦の画面の下の真ん中に出す、スキルと ULT の欄。1行に「キー 名前」と、使えるまでの残り (スキルは秒、ULT は %) を出す。
## 欄の背景は、使えるまでの度合いだけ塗る。使えるときは枠を光らせる。効果が続いている間は、残り時間を技の光の色で塗る。

const CREAM: Color = Color("f4f0e0")
const YELLOW: Color = Color("f2c14e")
const TEAL: Color = Color("4fb8a8")
const DARK: Color = Color("0a0a12")
const SHADE: Color = Color("2b2440")
const MID: Color = Color("544a78")
## 欄の大きさ (ドット) と、行の間
const ROW_SIZE: Vector2 = Vector2(116, 14)
const ROW_GAP: float = 1.0
## 技の操作の名前 (Input Map)
const ACTIONS: Array[StringName] = [&"skill", &"ult"]

## 出している状態。null なら何も出さない
var state: AbilityState
var _names: Array[Label] = []
var _values: Array[Label] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(ROW_SIZE.x, ROW_SIZE.y * 2.0 + ROW_GAP)
	for slot: int in 2:
		var top: float = slot * (ROW_SIZE.y + ROW_GAP)
		_names.append(_label(Rect2(3, top, ROW_SIZE.x - 30, ROW_SIZE.y), HORIZONTAL_ALIGNMENT_LEFT))
		_values.append(_label(Rect2(ROW_SIZE.x - 30, top, 27, ROW_SIZE.y), HORIZONTAL_ALIGNMENT_RIGHT))


func show_state(value: AbilityState) -> void:
	state = value
	visible = state != null and (state.skill != null or state.ult != null)
	if not visible:
		return
	for slot: int in 2:
		var settings: AbilitySettings = state.settings_of(slot as AbilityState.Slot)
		var key: String = UserSettings.describe(UserSettings.event_of(ACTIONS[slot]))
		_names[slot].text = "%s %s" % [key, tr(settings.name_key)] if settings else ""
		_values[slot].text = value_text(state, slot as AbilityState.Slot)
	queue_redraw()


## 欄の右に出す残り。使えるなら空。スキルは残りの秒 (切り上げ)、ULT はたまった割合 (%)。
static func value_text(abilities: AbilityState, slot: AbilityState.Slot) -> String:
	if abilities.settings_of(slot) == null or abilities.can_use(slot):
		return ""
	if abilities.is_active(slot):
		return ""
	if slot == AbilityState.Slot.SKILL:
		return str(ceili(abilities.skill_left))
	return "%d%%" % floori(abilities.ult_charge * 100.0)


func _draw() -> void:
	if state == null:
		return
	for slot: int in 2:
		var settings: AbilitySettings = state.settings_of(slot as AbilityState.Slot)
		if settings == null:
			continue
		var rect: Rect2 = Rect2(Vector2(0, slot * (ROW_SIZE.y + ROW_GAP)), ROW_SIZE)
		draw_rect(rect, Color(DARK, 0.75))
		var inner: Rect2 = rect.grow(-1.0)
		var share: float = state.ready_share(slot as AbilityState.Slot)
		var fill: Color = SHADE
		if state.is_active(slot as AbilityState.Slot):
			# 効果の残り時間を、技の光の色で塗る。
			share = state.effect_left[slot] / settings.duration
			fill = Color(settings.glow_color, 0.6)
		draw_rect(Rect2(inner.position, Vector2(roundf(inner.size.x * clampf(share, 0.0, 1.0)), inner.size.y)), fill)
		var frame: Color = MID
		if state.can_use(slot as AbilityState.Slot):
			frame = YELLOW if slot == AbilityState.Slot.SKILL else TEAL
		draw_rect(rect, frame, false, 1.0)


func _label(rect: Rect2, align: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_color_override("font_color", CREAM)
	label.add_theme_color_override("font_outline_color", DARK)
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label
