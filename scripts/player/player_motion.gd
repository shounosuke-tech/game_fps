class_name PlayerMotion
extends RefCounted
## 移動の計算だけを行う。ノードに依存しない。


## 指定した高さまで跳ぶための初速を返す。
static func jump_velocity(height: float, gravity: float) -> float:
	return sqrt(2.0 * gravity * height)


## 入力 (x: 左右, y: 前後) を、向いている方角に合わせた水平方向へ変換する。
static func wish_direction(input: Vector2, yaw: float) -> Vector3:
	return Vector3(input.x, 0.0, input.y).limit_length(1.0).rotated(Vector3.UP, yaw)


## 地上での次の水平速度を返す。
## 入力の方へ進んでいて、走る速さより速いとき (技でつけた勢い) は、overspeed_decay でゆっくり落とす。
static func ground_velocity(
	current: Vector3, direction: Vector3, speed: float, settings: PlayerSettings, delta: float
) -> Vector3:
	if direction.is_zero_approx():
		return current.move_toward(Vector3.ZERO, settings.deceleration * delta)
	var keep: float = speed
	if current.dot(direction) > 0.0 and current.length() > settings.sprint_speed + 0.01:
		keep = maxf(speed, current.length() - settings.overspeed_decay * delta)
	return current.move_toward(direction * keep, settings.acceleration * delta)


## 空中での次の水平速度を返す。勢いを保ったまま曲がれるが、元の速さより速くはならない。
static func air_velocity(
	current: Vector3, direction: Vector3, settings: PlayerSettings, delta: float
) -> Vector3:
	# キーの方向の速さが足りない分だけを加える。すでに速く動いていれば、勢いはそのまま残る。
	var missing: float = settings.air_control_speed * direction.length() - current.dot(direction.normalized())
	if direction.is_zero_approx() or missing <= 0.0:
		return current
	var gain: float = minf(settings.air_acceleration * delta, missing)
	var limit: float = maxf(current.length(), settings.air_control_speed)
	return (current + direction.normalized() * gain).limit_length(limit)


## タップストレイフ: 勢いの向きを direction の方へ、最大 tap_strafe_turn 度まで曲げ、速さを少し落とす。
static func tap_strafe_velocity(current: Vector3, direction: Vector3, settings: PlayerSettings) -> Vector3:
	var limit: float = deg_to_rad(settings.tap_strafe_turn)
	var angle: float = current.signed_angle_to(direction, Vector3.UP)
	return current.rotated(Vector3.UP, clampf(angle, -limit, limit)) * settings.tap_strafe_speed_keep


## 壁ジャンプした後の水平の速度。壁へ向かう分を消し、壁と平行な分は残して、壁から離れる向きへ押し出す。
## wall は壁の向き (壁からプレイヤーへ向かう水平の単位ベクトル)。
static func wall_jump_velocity(horizontal: Vector3, wall: Vector3, push_speed: float) -> Vector3:
	var along: Vector3 = horizontal - wall * horizontal.dot(wall)
	return along + wall * push_speed


## スライディング中の次の水平速度を返す。
static func slide_velocity(
	current: Vector3, direction: Vector3, settings: PlayerSettings, delta: float
) -> Vector3:
	var next: Vector3 = current.move_toward(Vector3.ZERO, settings.slide_deceleration * delta)
	# 後ろ向きの入力では曲がらない。
	if direction.is_zero_approx() or current.dot(direction) <= 0.0:
		return next
	var limit: float = deg_to_rad(settings.slide_turn_rate) * delta
	var angle: float = current.signed_angle_to(direction, Vector3.UP)
	return next.rotated(Vector3.UP, clampf(angle, -limit, limit))
