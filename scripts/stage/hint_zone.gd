class_name HintZone
extends Area3D
## プレイヤーが入ると、画面に案内を出す。

signal entered(key: String)

## 案内を出し直す間隔 (秒)。hold のとき、中にいる間はこの間隔で出し直し、案内を消さない。
const HOLD_INTERVAL: float = 0.5

## 案内の翻訳キー
@export var key: String
## 中にいる間、案内を出し続けるなら true
@export var hold: bool = false

var _hold_wait: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not hold or not monitoring:
		return
	_hold_wait -= delta
	if _hold_wait > 0.0:
		return
	for body: Node3D in get_overlapping_bodies():
		if body is Player:
			_on_body_entered(body)
			return


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_hold_wait = HOLD_INTERVAL
		entered.emit(key)
