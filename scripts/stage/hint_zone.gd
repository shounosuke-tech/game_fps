class_name HintZone
extends Area3D
## プレイヤーが入ると、画面に案内を出す。

signal entered(key: String)

## 案内の翻訳キー
@export var key: String


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		entered.emit(key)
