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
## 残りの体力 (deploy_health が 0 なら壊れない)
var health: int = 0

## 壊れた (部屋と通信なしだけ。参加者にも消させるため)
signal broken

## 当たって光る時間 (秒)
const HIT_FLASH_TIME: float = 0.1
const HIT_FLASH_COLOR: Color = Color("f4f4f4")

var _materials: Array[ShaderMaterial] = []
var _flash_left: float = 0.0


func setup(at: Transform3D, by: Player, ability: AbilitySettings, deploy_id: int, is_authority: bool) -> void:
	transform = at
	owner_player = by
	settings = ability
	id = deploy_id
	authority = is_authority
	time_left = ability.deploy_time
	health = ability.deploy_health


func _physics_process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()
	if _flash_left > 0.0:
		_flash_left -= delta
		_set_flash(1.0 if _flash_left > 0.0 else 0.0)


## source の弾で壊れ得るなら true。置いた人の弾と、壊れない物では false。
func breakable_by(source: Node) -> bool:
	return health > 0 and settings.deploy_health > 0 and source != owner_player


## source の弾で体力が減るなら true (決める側だけ)。
func accepts_damage_from(source: Node) -> bool:
	return authority and breakable_by(source)


## 弾や素手が当たった。体力を減らし、0 になったら壊れる。壊れたら true。
func take_damage(amount: int, source: Node = null) -> bool:
	if not accepts_damage_from(source):
		return false
	show_hit()
	health = maxi(health - amount, 0)
	if health > 0:
		return false
	break_apart()
	broken.emit()
	return true


## 当たって一瞬光る。
func show_hit() -> void:
	_flash_left = HIT_FLASH_TIME
	_set_flash(1.0)


## 壊れる音を鳴らして消える (音は置いた場所に残す)。
func break_apart() -> void:
	if settings.break_sound and get_parent():
		var sound: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		sound.bus = &"SFX"
		sound.unit_size = 8.0
		sound.stream = settings.break_sound
		sound.position = global_position + Vector3.UP
		sound.finished.connect(sound.queue_free)
		get_parent().add_child(sound)
		sound.play()
	queue_free()


func _set_flash(amount: float) -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("flash_color", HIT_FLASH_COLOR)
		material.set_shader_parameter("flash", amount)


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
	var material: ShaderMaterial = ToonPalette.make_material(ramp)
	_materials.append(material)
	mesh.material = material
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = at
	parent.add_child(instance)
	return instance


## 弾と人を止める当たり (壁と同じ層)。
func _solid(size: Vector3, at: Vector3, cylinder: bool = false) -> StaticBody3D:
	var body: DeployableSolid = DeployableSolid.new()
	body.deployable = self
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
