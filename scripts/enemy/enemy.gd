class_name Enemy
extends CharacterBody3D
## 敵の共通部分（気付く、追う、予備動作、被弾、倒れる）。
## 攻撃のしかたは、種類ごとのスクリプト (ShooterEnemy, MeleeEnemy) が _can_attack と _attack で決める。

signal died

const WORLD_MASK: int = 0b1
const ACCELERATION: float = 30.0
const GRAVITY: float = 22.0
const PATH_INTERVAL: float = 0.2

@export var settings: EnemySettings
## 倒れたときに落とす物。空なら何も落とさない。
@export var drop_scene: PackedScene

var health: int
var brain: EnemyBrain

var _player: Player
var _path_wait: float = 0.0
var _tween: Tween
var _contact_wait: float = 0.0

@onready var _agent: NavigationAgent3D = $Agent
@onready var _model: EnemyModel = $Model
@onready var _notice_mark: Sprite3D = $NoticeMark
@onready var _eye: Marker3D = $Eye
@onready var _hitboxes: Array[Hitbox] = [$Head, $Body]
@onready var _notice_sound: AudioStreamPlayer3D = $NoticeSound
@onready var _windup_sound: AudioStreamPlayer3D = $WindupSound
@onready var _attack_sound: AudioStreamPlayer3D = $AttackSound
@onready var _contact: Area3D = $Contact


func _ready() -> void:
	health = settings.max_health
	brain = EnemyBrain.new(settings)
	_player = get_tree().get_first_node_in_group("player") as Player


func _physics_process(delta: float) -> void:
	if health > 0 and is_instance_valid(_player) and _player.health > 0:
		var distance: float = global_position.distance_to(_player.global_position)
		# 攻撃できるかの判定は重いことがあるので、攻撃を始められるときだけ行う。
		var ready_to_attack: bool = (
			brain.state == EnemyBrain.State.CHASE and distance <= settings.attack_range
		)
		var can_attack: bool = ready_to_attack and _can_attack()
		match brain.advance(delta, can_attack or _sees_player(), distance, can_attack):
			EnemyBrain.Event.NOTICED:
				_notice_sound.play()
			EnemyBrain.Event.WINDUP_STARTED:
				_windup_sound.play()
			EnemyBrain.Event.FIRED:
				_attack_sound.play()
				_model.show_attack()
				_attack()
		_touch_player(delta)
		_move(_wish_direction(distance, delta), delta)
		_notice_mark.visible = brain.state == EnemyBrain.State.NOTICE
	else:
		_move(Vector3.ZERO, delta)


## ダメージを受ける。この一撃で倒れたら true を返す。
func take_damage(amount: int, _source: Node = null) -> bool:
	if health <= 0:
		return false
	health = maxi(health - amount, 0)
	if brain.alert():
		_notice_sound.play()
	_model.show_hurt()
	if health > 0:
		return false
	for hitbox: Hitbox in _hitboxes:
		hitbox.collision_layer = 0
	_notice_mark.hide()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_drop_item()
	_tween.tween_interval(1.0)
	_tween.tween_callback(queue_free)
	died.emit()
	return true


func _drop_item() -> void:
	if drop_scene == null:
		return
	var item: Node3D = drop_scene.instantiate() as Node3D
	item.position = position
	# 物理の判定の途中で呼ばれることがあるので、追加は後回しにする。
	get_parent().add_child.call_deferred(item)


## 攻撃を始めてよいなら true。攻撃が届く距離にいるときだけ呼ばれる。種類ごとに書き換える。
func _can_attack() -> bool:
	return _sees_player()


## 予備動作が終わった瞬間に呼ばれる。種類ごとに書き換える。
func _attack() -> void:
	pass


## 攻撃した後の硬直中に動く向き。種類ごとに書き換える。
func _recover_direction(_distance: float) -> Vector3:
	return Vector3.ZERO


## 触れている間、一定の間隔でダメージを与える。
func _touch_player(delta: float) -> void:
	_contact_wait = maxf(_contact_wait - delta, 0.0)
	if _contact_wait > 0.0 or settings.contact_damage <= 0 or not _contact.overlaps_body(_player):
		return
	_contact_wait = settings.contact_interval
	_player.take_damage(settings.contact_damage)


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
			return _recover_direction(distance)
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


## 体の向きと腕の構えで向ける相手の位置 (胴の中心)。相手がいなければ自分の位置。
func target_position() -> Vector3:
	if is_instance_valid(_player):
		return _player.body_center()
	return global_position


## 頭の中心の高さ (足元から。当たり判定の頭と同じ)。
func head_height() -> float:
	return _hitboxes[0].position.y
