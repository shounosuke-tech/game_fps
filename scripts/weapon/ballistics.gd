class_name Ballistics
extends RefCounted
## 弾の散り方と、距離による威力の低下の計算。ノードに依存しない。
## 散り方は撃った数から決まる乱数で決め、部屋と参加者で同じになるようにする。

## 跳ね返った弾を、当たった面から離す距離 (m)
const BOUNCE_LIFT: float = 0.01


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


## 跳ね返る弾の道筋。resolve(from, to, bounced) は intersect_ray と同じ形の辞書を返す。
## bounced は跳ね返った後の区間なら true (撃った本人にも当たり得る)。
## 壁に当たると、最大 bounces 回まで跳ね返る。is_body(collider) が true の物 (人や敵) に当たると止まる。
## 届く距離 max_range は、跳ね返った後の道のりも含む。
## 返すのは区間の配列。区間は {"from", "to", "hit" (何にも当たらなければ空), "distance" (撃った所から to までの道のり)}。
static func trace(resolve: Callable, from: Vector3, direction: Vector3, max_range: float, bounces: int, is_body: Callable) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	var start: Vector3 = from
	var heading: Vector3 = direction.normalized()
	var travelled: float = 0.0
	for bounce: int in bounces + 1:
		var left: float = max_range - travelled
		if left <= 0.0:
			break
		var hit: Dictionary = resolve.call(start, start + heading * left, bounce > 0)
		var end: Vector3 = hit["position"] if not hit.is_empty() else start + heading * left
		travelled += start.distance_to(end)
		segments.append({"from": start, "to": end, "hit": hit, "distance": travelled})
		if hit.is_empty() or is_body.call(hit["collider"]):
			break
		var normal: Vector3 = hit["normal"]
		if normal.is_zero_approx():
			break
		heading = heading.bounce(normal.normalized())
		# 当たった面から少し離して、同じ面にもう一度当たらないようにする。
		start = end + normal.normalized() * BOUNCE_LIFT
	return segments
