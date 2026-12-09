class_name StageDoor
extends StaticBody3D
## 指定した敵や的をすべて倒すと開く扉。スキルの台など、倒す以外の条件にも使える。

signal opened

const RISE_TIME: float = 0.6
const RISE_HEIGHT: float = 3.0

## 条件を満たす必要がある相手。required_signal のシグナルを持つノードを指定する。
@export var required: Array[Node] = []
## 相手が条件を満たしたときに出すシグナルの名前。
@export var required_signal: StringName = &"died"
@export var hint_key: String = "HINT_DOOR_ENEMIES"
@export var open_material: Material
## 倒れたときに再開する位置と向き。扉の先に置いた目印を指定する。
@export var respawn_point: Node3D

var is_open: bool = false

var _remaining: Dictionary[Node, bool] = {}

@onready var _panel: MeshInstance3D = $Panel
@onready var _lamp: MeshInstance3D = $Lamp
@onready var _collision: CollisionShape3D = $Collision
@onready var _hint: HintZone = $HintZone
@onready var _sound: AudioStreamPlayer3D = $OpenSound


func _ready() -> void:
	_hint.key = hint_key
	for node: Node in required:
		_remaining[node] = true
		node.connect(required_signal, _on_required_died.bind(node))


func _on_required_died(node: Node) -> void:
	_remaining.erase(node)
	if _remaining.is_empty() and not is_open:
		_open()


## 再開時に、開いた状態へすぐ切り替える。倒す必要があった相手も取り除く。
func open_now() -> void:
	is_open = true
	_collision.disabled = true
	_hint.monitoring = false
	_lamp.material_override = open_material
	_panel.hide()
	for node: Node in _remaining:
		node.queue_free()
	_remaining.clear()


func respawn_transform() -> Transform3D:
	return respawn_point.global_transform


func _open() -> void:
	is_open = true
	_collision.set_deferred("disabled", true)
	_hint.set_deferred("monitoring", false)
	_lamp.material_override = open_material
	_sound.play()
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(_panel, "position:y", _panel.position.y + RISE_HEIGHT, RISE_TIME)
	tween.tween_callback(_panel.hide)
	opened.emit()
