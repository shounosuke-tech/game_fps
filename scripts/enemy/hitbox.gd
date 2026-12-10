class_name Hitbox
extends Area3D
## 弾が当たる部位。受けたダメージを、シーンの根元のノードに伝える。

## 弱点なら、武器の弱点倍率がかかる
@export var is_weak_point: bool = false


## source は撃った相手。この一撃で倒れたら true を返す。
func take_damage(amount: int, source: Node = null) -> bool:
	return owner.call("take_damage", amount, source)
