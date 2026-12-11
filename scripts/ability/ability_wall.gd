class_name AbilityWall
extends AbilityDeployable
## 対戦の技で立てる壁。弾と人を止め、決めた時間で消える。相手の弾で壊れる。
## 金属の枠に、光る板をはめた見た目。

const FRAME_WIDTH: float = 0.12


func _ready() -> void:
	var size: Vector3 = settings.wall_size
	var middle: Vector3 = Vector3(0.0, size.y * 0.5, 0.0)
	_solid(size, middle)
	_part(self, "glow_orange", middle, Vector3(size.x - FRAME_WIDTH * 2.0, size.y - FRAME_WIDTH * 2.0, size.z * 0.6))
	# 枠: 左右の柱と、上下の横木
	for side: float in [-1.0, 1.0]:
		_part(self, "metal", Vector3(side * (size.x - FRAME_WIDTH) * 0.5, size.y * 0.5, 0.0), Vector3(FRAME_WIDTH, size.y, size.z))
	for height: float in [FRAME_WIDTH * 0.5, size.y - FRAME_WIDTH * 0.5]:
		_part(self, "metal", Vector3(0.0, height, 0.0), Vector3(size.x, FRAME_WIDTH, size.z))
