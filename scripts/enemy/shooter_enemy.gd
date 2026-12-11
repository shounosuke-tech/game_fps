class_name ShooterEnemy
extends Enemy
## 離れた所から、目で見て避けられる遅い弾を撃つ敵。

const BULLET_SCENE: PackedScene = preload("res://scenes/enemy_bullet.tscn")
## 弾の通り道を調べる球の半径 (m)。弾の半径より少し大きくし、角にかすらないようにする。
const SHOT_CLEARANCE: float = 0.15
## 弾を撃ち出す高さ (m)。前にあるものほど優先する。
const MUZZLE_HEIGHTS: Array[float] = [1.2, 1.65, 0.6]

var _strafe_side: float = 1.0
var _burst_left: int = 0
var _burst_wait: float = 0.0
var _shot_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	super()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = SHOT_CLEARANCE
	_shot_query.shape = sphere
	_shot_query.collision_mask = WORLD_MASK


func _physics_process(delta: float) -> void:
	if _burst_left > 0:
		if health <= 0 or not is_instance_valid(_player) or _player.health <= 0:
			_burst_left = 0
		else:
			_burst_wait -= delta
			if _burst_wait <= 0.0:
				_attack_sound.play()
				_fire()
	super(delta)


func _can_attack() -> bool:
	return not _find_shot().is_empty()


func _attack() -> void:
	_strafe_side = 1.0 if randf() < 0.5 else -1.0
	_burst_left = (settings as ShooterSettings).burst_count
	_fire()


## 1発撃ち、続きがあれば次の弾までの時間を決める。
func _fire() -> void:
	var config: ShooterSettings = settings as ShooterSettings
	var bullet: EnemyBullet = BULLET_SCENE.instantiate() as EnemyBullet
	get_parent().add_child(bullet)
	# 相手の動きは先読みしない。横に動けば避けられるようにするため。
	var shot: PackedVector3Array = _find_shot()
	if shot.is_empty():
		# 予備動作や連射の間に隠れられたら、隠れた場所へそのまま撃つ。
		shot = [global_position + Vector3.UP * MUZZLE_HEIGHTS[0], _player.body_center()]
	var bullet_velocity: Vector3 = shot[0].direction_to(shot[1]) * config.bullet_speed
	bullet.launch(shot[0], bullet_velocity, config.bullet_damage)
	_burst_left -= 1
	_burst_wait = config.burst_interval
	_model.show_attack()


## 撃った後は横に動き、近づかれていたら後ずさりする。
func _recover_direction(distance: float) -> Vector3:
	var toward: Vector3 = _flat_direction_to(_player.global_position)
	if distance < (settings as ShooterSettings).retreat_distance:
		return -toward
	if is_on_wall():
		_strafe_side = -_strafe_side
	return toward.cross(Vector3.UP) * _strafe_side


## 障害物に当たらずに届く弾道を探し、[撃ち出す位置, 狙う位置] を返す。なければ空を返す。
func _find_shot() -> PackedVector3Array:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for aim: Vector3 in _player.aim_points():
		for height: float in MUZZLE_HEIGHTS:
			var from: Vector3 = global_position + Vector3.UP * height
			_shot_query.transform = Transform3D(Basis.IDENTITY, from)
			_shot_query.motion = aim - from
			if space.cast_motion(_shot_query)[0] >= 1.0:
				return [from, aim]
	return []
