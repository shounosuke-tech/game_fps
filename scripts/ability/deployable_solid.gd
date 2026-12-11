class_name DeployableSolid
extends StaticBody3D
## 技で置いた物の当たり。弾と人を止め、弾や素手のダメージを置いた物 (AbilityDeployable) へ渡す。

var deployable: AbilityDeployable


## source の弾で体力が減るなら true (決める側で、置いた人以外の弾、壊れる物だけ)。
func accepts_damage_from(source: Node) -> bool:
	return is_instance_valid(deployable) and deployable.accepts_damage_from(source)


## 弾が当たった。体力を減らす。壊れたら true。
func take_damage(amount: int, source: Node = null) -> bool:
	return is_instance_valid(deployable) and deployable.take_damage(amount, source)


## 当たった様子 (光る) だけを出す (参加者の画面で、自分の弾が当たったとき)。
func show_hit(source: Node) -> void:
	if is_instance_valid(deployable) and deployable.breakable_by(source):
		deployable.show_hit()
