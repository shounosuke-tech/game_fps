class_name LagCompensation
extends RefCounted
## 巻き戻した体の位置に、弾 (光線) が当たるかを計算する。物理の世界は使わない。
## 体の当たり判定は、頭 (球) と胴 (縦の円柱)。形は対戦用の体 (versus_player.tscn) に合わせる。

const HEAD_RADIUS: float = 0.22
const HEAD_DROP: float = 0.2
const BODY_RADIUS: float = 0.35


## 光線 (from から dir の向き、長さ max_distance まで) が pose の体に当たれば、
## [距離, 頭なら true] を返す。当たらなければ空の配列を返す。
static func hit_body(from: Vector3, dir: Vector3, max_distance: float, pose: PoseHistory.Pose) -> Array:
	if not pose.alive:
		return []
	var best: float = INF
	var weak: bool = false
	var head: float = ray_sphere(from, dir, pose.position + Vector3.UP * (pose.height - HEAD_DROP), HEAD_RADIUS)
	if head >= 0.0 and head < best:
		best = head
		weak = true
	var body_height: float = pose.height - HEAD_DROP * 2.0
	var body: float = ray_cylinder(from, dir, pose.position, BODY_RADIUS, body_height)
	if body >= 0.0 and body < best:
		best = body
		weak = false
	if best > max_distance:
		return []
	return [best, weak]


## 光線が球に当たる距離。当たらなければ -1。dir は長さ 1。
static func ray_sphere(from: Vector3, dir: Vector3, center: Vector3, radius: float) -> float:
	var offset: Vector3 = from - center
	var b: float = offset.dot(dir)
	var c: float = offset.length_squared() - radius * radius
	var discriminant: float = b * b - c
	if discriminant < 0.0:
		return -1.0
	var root: float = sqrt(discriminant)
	var t: float = -b - root
	if t < 0.0:
		t = -b + root
	return t if t >= 0.0 else -1.0


## 光線が縦の円柱 (底面の中心 base、半径、高さ) に当たる距離。当たらなければ -1。dir は長さ 1。
static func ray_cylinder(from: Vector3, dir: Vector3, base: Vector3, radius: float, height: float) -> float:
	var best: float = INF
	# 側面
	var flat_dir: Vector2 = Vector2(dir.x, dir.z)
	var flat_offset: Vector2 = Vector2(from.x - base.x, from.z - base.z)
	var a: float = flat_dir.length_squared()
	if a > 0.000001:
		var b: float = flat_offset.dot(flat_dir)
		var c: float = flat_offset.length_squared() - radius * radius
		var discriminant: float = b * b - a * c
		if discriminant >= 0.0:
			var root: float = sqrt(discriminant)
			for t: float in [(-b - root) / a, (-b + root) / a]:
				var y: float = from.y + dir.y * t
				if t >= 0.0 and y >= base.y and y <= base.y + height:
					best = minf(best, t)
					break
	# 上と下の面
	if absf(dir.y) > 0.000001:
		for cap: float in [base.y, base.y + height]:
			var t: float = (cap - from.y) / dir.y
			if t >= 0.0:
				var point: Vector3 = from + dir * t
				if Vector2(point.x - base.x, point.z - base.z).length() <= radius:
					best = minf(best, t)
	return best if best < INF else -1.0
