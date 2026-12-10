class_name GunPickup
extends Area3D
## 床に置かれた対戦の銃。拾う判定は試合 (VersusMain) が行う。ここは見た目と、拾えるかどうかだけを持つ。
## マップに置いた物は、拾われてもしばらくするとまた現れる。人が置いていった物は、時間が来たら消える。

const BOB_HEIGHT: float = 0.06
const BOB_SPEED: float = 3.0
## 拾える範囲の外側に足す余裕 (m)。体の半径ぶん
const BODY_MARGIN: float = 0.4

@export var gun: WeaponSettings

## 部屋と参加者で同じ物を指す番号
var id: int = -1
## 人が置いていった銃なら true。また現れない
var dropped: bool = false
## 置いていった銃の、弾倉と予備の弾の合計。-1 なら新品 (弾倉は満タン、予備は gun.start_reserve)
var rounds: int = -1
## また現れるまで、または消えるまでの残り時間 (秒)。試合が進める
var time_left: float = 0.0

var _time: float = 0.0

@onready var _sprite: Sprite3D = $Sprite
@onready var _sprite_y: float = _sprite.position.y
@onready var _sound: AudioStreamPlayer = $Sound
@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	add_to_group("gun_pickups")
	_sprite.texture = gun.world_texture
	_time = randf() * TAU


func _process(delta: float) -> void:
	_time += delta
	_sprite.position.y = _sprite_y + sin(_time * BOB_SPEED) * BOB_HEIGHT


func is_available() -> bool:
	return _sprite.visible


## body の足元が、本当に拾える範囲にいるか。重なりの判定は、体を瞬間移動した直後に古い位置のまま残ることがあるので、位置でも確かめる。
func reaches(body: Node3D) -> bool:
	var box: BoxShape3D = _shape.shape as BoxShape3D
	var offset: Vector3 = body.global_position - _shape.global_position
	var half: Vector3 = box.size / 2.0 + Vector3(BODY_MARGIN, 0.0, BODY_MARGIN)
	return absf(offset.x) <= half.x and absf(offset.z) <= half.z and offset.y <= half.y and offset.y >= -half.y - 2.0


## 拾ったときの [弾倉, 予備]。
func ammo_for_taker() -> Array[int]:
	if rounds < 0:
		return [gun.magazine_size, gun.start_reserve]
	var ammo: int = mini(rounds, gun.magazine_size)
	return [ammo, rounds - ammo]


## 拾われた。by_local_player なら拾った音を鳴らす。
func take(by_local_player: bool) -> void:
	_sprite.hide()
	if by_local_player:
		_sound.play()


## また現れた。
func restore() -> void:
	_sprite.show()
