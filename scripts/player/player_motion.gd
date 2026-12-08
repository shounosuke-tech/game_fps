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
static func ground_velocity(
	current: Vector3, direction: Vector3, speed: float, settings: PlayerSettings, delta: float
) -> Vector3:
	var rate: float = settings.deceleration if direction.is_zero_approx() else settings.acceleration
	return current.move_toward(direction * speed, rate * delta)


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
