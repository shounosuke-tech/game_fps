class_name Casing
extends Sprite2D
## 手元の画面で、排莢口から飛び出して落ちていく薬莢。見た目だけで、遊びには関わらない。

## 落ちる速さの増え方 (ドット/秒^2)
const GRAVITY: float = 520.0
## 回る絵を1枚進める時間 (秒)
const SPIN_TIME: float = 0.04
## 消えるまでの時間 (秒)
const LIFETIME: float = 0.7

var velocity: Vector2 = Vector2.ZERO
var _age: float = 0.0


## 薬莢の絵 (4枚)、出す位置、飛ぶ速さ (ドット/秒) を決めて出す。
func start(sheet: Texture2D, at: Vector2, speed: Vector2) -> void:
	texture = sheet
	hframes = 4
	position = at
	velocity = speed


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	velocity.y += GRAVITY * delta
	position += velocity * delta
	frame = int(_age / SPIN_TIME) % 4
