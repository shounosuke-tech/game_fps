class_name AbilityDeployable
extends Node3D
## 対戦の技で置く物 (壁、砲台) の共通の部分。置いた人、技の数値、消えるまでの時間を持つ。
## 部屋と参加者の両方に、同じ番号で置く。消える時間は、それぞれが数える。

## 置いた物の番号 (部屋と参加者で同じ)
var id: int = -1
## 置いた人
var owner_player: Player
var settings: AbilitySettings
## 消えるまでの残り時間 (秒)
var time_left: float = 0.0
## 体力やダメージを決める側なら true (部屋と通信なし)
var authority: bool = true


func setup(at: Transform3D, by: Player, ability: AbilitySettings, deploy_id: int, is_authority: bool) -> void:
	transform = at
	owner_player = by
	settings = ability
	id = deploy_id
	authority = is_authority
	time_left = ability.deploy_time


func _physics_process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()


## 置く場所。player の足元から、向いている向きへ distance (m) 前。向きは player と同じ。
static func place_in_front(player: Player, distance: float) -> Transform3D:
	var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	return Transform3D(Basis(Vector3.UP, player.yaw), player.global_position + forward * distance)


## 色の段階 ramp で塗った箱 (または円柱) を足す。
func _part(parent: Node3D, ramp: String, at: Vector3, size: Vector3, cylinder: bool = false) -> MeshInstance3D:
	var mesh: PrimitiveMesh
	if cylinder:
		var tube: CylinderMesh = CylinderMesh.new()
		tube.radial_segments = 8
		tube.rings = 1
		tube.top_radius = size.x * 0.5
		tube.bottom_radius = size.x * 0.5
		tube.height = size.y
		mesh = tube
	else:
		var box: BoxMesh = BoxMesh.new()
		box.size = size
		mesh = box
	mesh.material = ToonPalette.make_material(ramp)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	parent.add_child(instance)
	return instance


## 弾と人を止める当たり (壁と同じ層)。
func _solid(size: Vector3, at: Vector3, cylinder: bool = false) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = Player.WORLD_MASK
	body.collision_mask = 0
	var shape: CollisionShape3D = CollisionShape3D.new()
	if cylinder:
		var tube: CylinderShape3D = CylinderShape3D.new()
		tube.radius = size.x * 0.5
		tube.height = size.y
		shape.shape = tube
	else:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = size
		shape.shape = box
	shape.position = at
	body.add_child(shape)
	add_child(body)
	return body
