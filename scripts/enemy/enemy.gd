class_name Enemy
extends CharacterBody3D

signal died

const BULLET_SCENE: PackedScene = preload("res://scenes/enemy_bullet.tscn")
const WORLD_MASK: int = 0b1
## 弾の通り道を調べる球の半径 (m)。弾の半径より少し大きくし、角にかすらないようにする。
const SHOT_CLEARANCE: float = 0.15
## 弾を撃ち出す高さ (m)。前にあるものほど優先する。
const MUZZLE_HEIGHTS: Array[float] = [1.2, 1.65, 0.6]
const ACCELERATION: float = 30.0
const GRAVITY: float = 22.0
const PATH_INTERVAL: float = 0.2
const HURT_TIME: float = 0.12
const WALK_FRAME_TIME: float = 0.18
const FRAME_WINDUP: int = 2
const FRAME_HURT: int = 3
const FRAME_DOWN: int = 4

@export var settings: EnemySettings

var health: int
var brain: EnemyBrain

var _player: Player
var _strafe_side: float = 1.0
var _path_wait: float = 0.0
var _hurt_left: float = 0.0
var _walk_time: float = 0.0
var _tween: Tween
var _shot_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

@onready var _agent: NavigationAgent3D = $Agent
@onready var _sprite: Sprite3D = $Sprite
@onready var _notice_mark: Sprite3D = $NoticeMark
@onready var _eye: Marker3D = $Eye
@onready var _hitboxes: Array[Hitbox] = [$Head, $Body]
@onready var _notice_sound: AudioStreamPlayer3D = $NoticeSound
@onready var _windup_sound: AudioStreamPlayer3D = $WindupSound
@onready var _shoot_sound: AudioStreamPlayer3D = $ShootSound


func _ready() -> void:
	health = settings.max_health
	brain = EnemyBrain.new(settings)
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = SHOT_CLEARANCE
	_shot_query.shape = sphere
	_shot_query.collision_mask = WORLD_MASK
	_player = get_tree().get_first_node_in_group("player") as Player


func _physics_process(delta: float) -> void:
	if health > 0 and is_instance_valid(_player) and _player.health > 0:
		var distance: float = global_position.distance_to(_player.global_position)
		# 通り道の計算は重いので、攻撃を始められるときだけ行う。
		var ready_to_attack: bool = (
			brain.state == EnemyBrain.State.CHASE and distance <= settings.attack_range
		)
		var can_shoot: bool = ready_to_attack and not _find_shot().is_empty()
		match brain.advance(delta, can_shoot or _sees_player(), distance, can_shoot):
			EnemyBrain.Event.NOTICED:
				_notice_sound.play()
			EnemyBrain.Event.WINDUP_STARTED:
				_windup_sound.play()
			EnemyBrain.Event.FIRED:
				_shoot()
		_move(_wish_direction(distance, delta), delta)
		_update_sprite(delta)
	else:
		_move(Vector3.ZERO, delta)


## ダメージを受ける。この一撃で倒れたら true を返す。
func take_damage(amount: int) -> bool:
	if health <= 0:
		return false
	health = maxi(health - amount, 0)
	_hurt_left = HURT_TIME
	if brain.alert():
		_notice_sound.play()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_sprite.scale = Vector3(1.15, 0.9, 1.0)
	_tween.tween_property(_sprite, "scale", Vector3.ONE, HURT_TIME)
	if health > 0:
		return false
	for hitbox: Hitbox in _hitboxes:
		hitbox.collision_layer = 0
	_sprite.frame = FRAME_DOWN
	_notice_mark.hide()
	_tween.tween_interval(1.0)
	_tween.tween_callback(queue_free)
	died.emit()
	return true


func _sees_player() -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		_eye.global_position, _player.eye_position(), WORLD_MASK
	)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _wish_direction(distance: float, delta: float) -> Vector3:
	match brain.state:
		EnemyBrain.State.CHASE:
			_path_wait -= delta
			if _path_wait <= 0.0:
				_path_wait = PATH_INTERVAL
				_agent.target_position = _player.global_position
			if _agent.is_navigation_finished():
				return Vector3.ZERO
			return _flat_direction_to(_agent.get_next_path_position())
		EnemyBrain.State.RECOVER:
			var toward: Vector3 = _flat_direction_to(_player.global_position)
			if distance < settings.retreat_distance:
				return -toward
			if is_on_wall():
				_strafe_side = -_strafe_side
			return toward.cross(Vector3.UP) * _strafe_side
	return Vector3.ZERO


func _flat_direction_to(point: Vector3) -> Vector3:
	var offset: Vector3 = point - global_position
	offset.y = 0.0
	return offset.normalized()


func _move(direction: Vector3, delta: float) -> void:
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(
		direction * settings.move_speed, ACCELERATION * delta
	)
	velocity = Vector3(horizontal.x, velocity.y, horizontal.z)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()


func _shoot() -> void:
	_shoot_sound.play()
	_strafe_side = 1.0 if randf() < 0.5 else -1.0
	var bullet: EnemyBullet = BULLET_SCENE.instantiate() as EnemyBullet
	get_parent().add_child(bullet)
	# 相手の動きは先読みしない。横に動けば避けられるようにするため。
	var shot: PackedVector3Array = _find_shot()
	if shot.is_empty():
		# 予備動作の間に隠れられたら、隠れた場所へそのまま撃つ。
		shot = [global_position + Vector3.UP * MUZZLE_HEIGHTS[0], _player.body_center()]
	var bullet_velocity: Vector3 = shot[0].direction_to(shot[1]) * settings.bullet_speed
	bullet.launch(shot[0], bullet_velocity, settings.bullet_damage)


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


func _update_sprite(delta: float) -> void:
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	_notice_mark.visible = brain.state == EnemyBrain.State.NOTICE
	_walk_time = _walk_time + delta if Vector2(velocity.x, velocity.z).length() > 0.5 else 0.0
	# 予備動作は避けるための合図なので、被弾の絵より優先する。
	if brain.state == EnemyBrain.State.WINDUP:
		_sprite.frame = FRAME_WINDUP
	elif _hurt_left > 0.0:
		_sprite.frame = FRAME_HURT
	else:
		_sprite.frame = int(_walk_time / WALK_FRAME_TIME) % 2
