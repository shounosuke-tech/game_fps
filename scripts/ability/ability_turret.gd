class_name AbilityTurret
extends AbilityDeployable
## 対戦の技で置く砲台。近くの見えている相手 (置いた人以外) を自動で撃つ。決めた時間で消える。相手の弾で壊れる。
## 撃つかどうかと当たりは、部屋と通信なしだけが決める。参加者の画面では、届いた知らせで撃つ様子だけを出す。

## 撃った。to は弾が届いた所 (光の筋と音を、他の人の画面にも出すため)
signal fired_at(to: Vector3)

## 砲口の高さ (m、足元から)
const MUZZLE_HEIGHT: float = 1.1
## 砲身の長さ (m)
const BARREL: float = 0.45
const BEAM_COLOR: Color = Color("f4b060")
const BEAM_WIDTH: float = 0.03
const BEAM_TIME: float = 0.06
## 頭が狙う向きへ回る速さ (ラジアン/秒)
const TURN_SPEED: float = 10.0

## 次に撃てるまでの残り時間 (秒)
var _cooldown: float = 0.0
var _head: Node3D
var _sound: AudioStreamPlayer3D
var _solid_body: StaticBody3D
## 狙っている向き (水平の角度)
var _aim_yaw: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = id * 7919 + 13
	_aim_yaw = 0.0
	_solid_body = _solid(Vector3(0.5, MUZZLE_HEIGHT, 0.5), Vector3(0.0, MUZZLE_HEIGHT * 0.5, 0.0), true)
	_part(self, "metal", Vector3(0.0, 0.08, 0.0), Vector3(0.7, 0.16, 0.7), true)
	_part(self, "black", Vector3(0.0, MUZZLE_HEIGHT * 0.5, 0.0), Vector3(0.18, MUZZLE_HEIGHT, 0.18), true)
	_head = Node3D.new()
	_head.position = Vector3(0.0, MUZZLE_HEIGHT, 0.0)
	add_child(_head)
	_part(_head, "chrome", Vector3.ZERO, Vector3(0.36, 0.24, 0.4))
	_part(_head, "glow_orange", Vector3(0.0, 0.03, -0.2), Vector3(0.22, 0.05, 0.02))
	_part(_head, "metal", Vector3(0.0, -0.03, -0.2 - BARREL * 0.5), Vector3(0.07, 0.07, BARREL))
	_sound = AudioStreamPlayer3D.new()
	_sound.bus = &"SFX"
	_sound.unit_size = 8.0
	_sound.stream = settings.turret_sound
	_head.add_child(_sound)


func _exit_tree() -> void:
	if _sound:
		_sound.stop()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_head.rotation.y = rotate_toward(_head.rotation.y, _aim_yaw - rotation.y, TURN_SPEED * delta)
	if not authority:
		return
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	var target: Player = find_target()
	if target == null:
		return
	_cooldown = 1.0 / settings.turret_rate
	shoot_at(target)


## 砲口の位置 (世界)。
func muzzle() -> Vector3:
	return global_position + Vector3.UP * MUZZLE_HEIGHT


## 狙える相手のうち、いちばん近い人。置いた人、倒れた人、守られている人は狙わない。壁の向こうは見えない。
func find_target() -> Player:
	var best: Player = null
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group("versus_players"):
		var other: Player = node as Player
		if other == null or other == owner_player or other.health <= 0 or other.is_protected() or other.get_world_3d() != get_world_3d():
			continue
		var distance: float = muzzle().distance_to(other.body_center())
		if distance > settings.turret_range or distance >= best_distance:
			continue
		if not _sees(other.body_center()):
			continue
		best = other
		best_distance = distance
	return best


## 相手の体の中心を狙って1発撃つ。散らばった弾が当たった人に威力を与える。
func shoot_at(target: Player) -> void:
	var from: Vector3 = muzzle()
	var aim: Vector3 = from.direction_to(target.body_center())
	var direction: Vector3 = Ballistics.spread_direction(aim, settings.turret_spread, _random.randi())
	var to: Vector3 = from + direction * settings.turret_range
	var exclude: Array[RID] = [_solid_body.get_rid()]
	if is_instance_valid(owner_player):
		exclude.append_array(owner_player.own_rids())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Player.WORLD_MASK | Player.HITBOX_LAYER, exclude)
	query.collide_with_areas = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		to = hit["position"]
		var hitbox: Hitbox = hit["collider"] as Hitbox
		var victim: Player = hitbox.owner as Player if hitbox else null
		if victim and not victim.is_protected():
			victim.take_damage(settings.turret_damage, owner_player if is_instance_valid(owner_player) else null)
	show_fire(to)
	fired_at.emit(to)


## 撃った様子 (頭の向き、光の筋、音) を出す。
func show_fire(to: Vector3) -> void:
	var offset: Vector3 = to - global_position
	_aim_yaw = atan2(-offset.x, -offset.z)
	Beam.spawn(get_parent(), muzzle(), to, BEAM_COLOR, BEAM_WIDTH, BEAM_TIME)
	if _sound.stream:
		_sound.play()


func _sees(point: Vector3) -> bool:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(muzzle(), point, Player.WORLD_MASK, [_solid_body.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
