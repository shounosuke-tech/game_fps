class_name Target
extends StaticBody3D
## 試験用の的。倒れると、しばらくして起き上がる。

signal died

@export var max_health: int = 100
## 倒れてから起き上がるまでの時間 (秒)
@export var respawn_time: float = 1.5

var health: int

var _tween: Tween

@onready var _sprite: Sprite3D = $Sprite
@onready var _collision: CollisionShape3D = $Collision


func _ready() -> void:
	health = max_health


## ダメージを受ける。この一撃で倒れたら true を返す。
func take_damage(amount: int, _source: Node = null) -> bool:
	if health <= 0:
		return false
	health = maxi(health - amount, 0)
	_sprite.frame = 1
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_sprite.scale = Vector3(1.3, 0.8, 1.0)
	if health > 0:
		_tween.tween_property(_sprite, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_callback(_sprite.set_frame.bind(0))
		return false
	_collision.set_deferred("disabled", true)
	_tween.tween_property(_sprite, "scale", Vector3(1.5, 0.05, 1.0), 0.12)
	_tween.tween_callback(_sprite.hide)
	_tween.tween_interval(respawn_time)
	_tween.tween_callback(_stand_up)
	_tween.tween_property(_sprite, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	died.emit()
	return true


func _stand_up() -> void:
	health = max_health
	_sprite.frame = 0
	_sprite.show()
	_collision.disabled = false
