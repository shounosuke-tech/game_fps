class_name EnemyBullet
extends Node3D
## まっすぐ飛び、壁かプレイヤーに当たると消える。

const LIFETIME: float = 6.0
const HIT_MASK: int = 0b101
const MAX_STEP: float = 0.15

var _velocity: Vector3
var _damage: int
var _age: float = 0.0
var _query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = 0.12
	_query.shape = sphere
	_query.collision_mask = HIT_MASK


func launch(from: Vector3, velocity: Vector3, damage: int) -> void:
	global_position = from
	_velocity = velocity
	_damage = damage
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	# 1回の移動が大きいとすり抜けるため、細かく分けて調べる。
	var motion: Vector3 = _velocity * delta
	var steps: int = maxi(ceili(motion.length() / MAX_STEP), 1)
	for i: int in steps:
		global_position += motion / steps
		_query.transform = Transform3D(Basis.IDENTITY, global_position)
		var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(_query, 4)
		if hits.is_empty():
			continue
		for hit: Dictionary in hits:
			var player: Player = hit["collider"] as Player
			if player:
				player.take_damage(_damage)
				break
		queue_free()
		return
