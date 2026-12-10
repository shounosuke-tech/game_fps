class_name VersusBody
extends Sprite3D
## 対戦で、他の人から見える体の絵。しゃがむと縮み、倒れると倒れた絵になる。自分の体は自分には見せない。

const FRAME_STAND: int = 0
const FRAME_DOWN: int = 1
const HURT_TIME: float = 0.12
const HURT_COLOR: Color = Color("e8433f")

var _player: Player
var _hurt_left: float = 0.0
## 立った体の高さ。体 (Player) の準備は、この絵より後に終わるので、最初の描画で読む。
var _stand_height: float = 0.0


func _ready() -> void:
	_player = owner as Player
	_player.damaged.connect(func() -> void: _hurt_left = HURT_TIME)


func _process(delta: float) -> void:
	if _stand_height <= 0.0:
		_stand_height = _player.body_height()
	visible = not _player.local
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	modulate = HURT_COLOR if _hurt_left > 0.0 else Color.WHITE
	frame = FRAME_DOWN if _player.health <= 0 else FRAME_STAND
	var squash: float = _player.body_height() / _stand_height if _player.health > 0 else 1.0
	scale.y = squash
	position.y = _stand_height * 0.5 * squash
