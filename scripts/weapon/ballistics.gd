class_name Ballistics
extends RefCounted
## 弾の散り方と、距離による威力の低下の計算。ノードに依存しない。
## 散り方は撃った数から決まる乱数で決め、部屋と参加者で同じになるようにする。


## shot 発目の、pellet 粒目の乱数の種。
static func seed_for(shot: int, pellet: int) -> int:
	return shot * 64 + pellet + 1


## aim の向きから、最大 degrees 度の円の中へ散らした向き。円の中は均等に散る。
static func spread_direction(aim: Vector3, degrees: float, seed_value: int) -> Vector3:
	if degrees <= 0.0:
		return aim
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	var angle: float = deg_to_rad(degrees) * sqrt(random.randf())
	var around: float = random.randf() * TAU
	var side: Vector3 = aim.cross(Vector3.UP)
	if side.is_zero_approx():
		side = aim.cross(Vector3.RIGHT)
	side = side.normalized()
	var up: Vector3 = side.cross(aim).normalized()
	var offset: Vector3 = (side * cos(around) + up * sin(around)) * tan(angle)
	return (aim + offset).normalized()


## distance (m) 先に当たったときの、威力の倍率。
static func falloff(settings: WeaponSettings, distance: float) -> float:
	if settings.falloff_start <= 0.0 or distance <= settings.falloff_start:
		return 1.0
	if distance >= settings.falloff_end or settings.falloff_end <= settings.falloff_start:
		return settings.falloff_min_multiplier
	var t: float = (distance - settings.falloff_start) / (settings.falloff_end - settings.falloff_start)
	return lerpf(1.0, settings.falloff_min_multiplier, t)
