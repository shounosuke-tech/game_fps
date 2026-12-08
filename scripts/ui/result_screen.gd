class_name ResultScreen
extends CanvasLayer
## 死亡とクリアの表示。

const DEATH_COLOR: Color = Color("e8433f")
const CLEAR_COLOR: Color = Color("f2c14e")

@onready var _title: Label = $Title
@onready var _detail: Label = $Detail
@onready var _hint: Label = $Hint
@onready var _death_sound: AudioStreamPlayer = $DeathSound
@onready var _clear_sound: AudioStreamPlayer = $ClearSound


func show_death() -> void:
	_show("RESULT_DEATH", DEATH_COLOR, "", "HINT_RETRY")
	_death_sound.play()


func show_clear(seconds: float) -> void:
	var detail: String = tr("RESULT_TIME").format({"time": format_time(seconds)})
	_show("RESULT_CLEAR", CLEAR_COLOR, detail, "HINT_AGAIN")
	_clear_sound.play()


## 秒を「分:秒.10分の1秒」にする。
static func format_time(seconds: float) -> String:
	var tenths: int = int(seconds * 10.0)
	var minutes: int = floori(tenths / 600.0)
	var whole_seconds: int = floori(tenths / 10.0) % 60
	return "%d:%02d.%d" % [minutes, whole_seconds, tenths % 10]


func _show(title_key: String, color: Color, detail: String, hint_key: String) -> void:
	_title.text = tr(title_key)
	_title.modulate = color
	_detail.text = detail
	_hint.text = tr(hint_key)
	show()
