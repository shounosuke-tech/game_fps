class_name ToonFigure
extends Node3D
## 箱、円柱、球を関節でつないだ立体の体。対戦の相手 (VersusModel) と1人用の敵 (EnemyModel) で共通の部分。
## 姿勢は BodyPose で計算し、関節に当てはめる。色は ToonPalette の4色に区切り、輪郭線を付ける。

## 歩幅 (m)。この距離を進むと、歩きの周期が半分進む
const STRIDE: float = 0.7
## これより速いと、歩きの強さが最大になる (m/s)
const FULL_WALK_SPEED: float = 5.0
## 歩きの強さが追いつく時間 (秒)
const WALK_SMOOTH_TIME: float = 0.08
## 腕の太さと、肩の位置 (肩の中心から)
const ARM_WIDTH: float = 0.09
const SHOULDER: Vector3 = Vector3(0.21, 0.0, 0.0)
const UPPER_ARM: float = 0.28
const FOREARM: float = 0.27

var pose: BodyPose = BodyPose.new()

var _materials: Array[ShaderMaterial] = []
var _last_position: Vector3 = Vector3.ZERO
var _root: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _arms: Node3D
var _thighs: Array[Node3D] = []
var _knees: Array[Node3D] = []
## 腕の部品 [上腕, 前腕, 手]。[右, 左]
var _arm_parts: Array[Array] = []


## 頭の中心の、世界での位置 (当たり判定の頭と合っているかを確かめるため)。
func head_center() -> Vector3:
	return _head.global_position


## 体の骨組みを組み立てる。腰、脚と靴、胴と首、頭、腕。
func _build_body(top: String, bottom: String, skin: String, shoe: String, forearm: String) -> void:
	_root = Node3D.new()
	add_child(_root)
	_pelvis = _joint(_root, Vector3.ZERO)
	_part(_pelvis, bottom, Vector3(0.0, 0.02, 0.0), Vector3(0.34, 0.16, 0.2))
	# 脚: 腰の関節に腿、膝の関節にすねと靴。
	for side: int in 2:
		var x: float = 0.1 if side == 0 else -0.1
		var hip: Node3D = _joint(_pelvis, Vector3(x, 0.0, 0.0))
		_part(hip, bottom, Vector3(0.0, -BodyPose.THIGH * 0.5, 0.0), Vector3(0.15, BodyPose.THIGH, 0.16))
		var knee: Node3D = _joint(hip, Vector3(0.0, -BodyPose.THIGH, 0.0))
		_part(knee, bottom, Vector3(0.0, -BodyPose.SHIN * 0.5, 0.0), Vector3(0.13, BodyPose.SHIN, 0.14))
		_part(knee, shoe, Vector3(0.0, -BodyPose.SHIN - BodyPose.FOOT * 0.5, -0.04), Vector3(0.13, BodyPose.FOOT, 0.25))
		_thighs.append(hip)
		_knees.append(knee)
	# 胴と首
	_torso = _joint(_pelvis, Vector3(0.0, 0.0, 0.0))
	_part(_torso, top, Vector3(0.0, BodyPose.TORSO * 0.55, 0.0), Vector3(0.42, BodyPose.TORSO * 0.8, 0.23))
	_part(_torso, skin, Vector3(0.0, BodyPose.TORSO + 0.03, 0.0), Vector3(0.09, 0.07, 0.09), true)
	# 頭 (中心を軸に回す)。前は -z。
	_head = _joint(_torso, Vector3(0.0, BodyPose.TORSO + BodyPose.NECK, 0.0))
	_part(_head, skin, Vector3.ZERO, Vector3(0.21, 0.27, 0.23), false, true)
	# 腕: 肩の高さの中心を、上下の向きに合わせて回す。腕は毎回、肩から手へ渡す。
	_arms = _joint(_torso, Vector3(0.0, BodyPose.TORSO - BodyPose.SHOULDER_DROP, 0.0))
	for side: int in 2:
		var upper: Node3D = _part(_arms, top, Vector3.ZERO, Vector3(ARM_WIDTH, ARM_WIDTH, 1.0))
		var lower: Node3D = _part(_arms, forearm, Vector3.ZERO, Vector3(ARM_WIDTH * 0.9, ARM_WIDTH * 0.9, 1.0))
		var hand: Node3D = _part(_arms, skin, Vector3.ZERO, Vector3(0.08, 0.09, 0.09))
		_arm_parts.append([upper, lower, hand])


## 歩きの周期と強さを、進んだ距離から進める (通信で届いた位置の動きにも合う)。
func _advance_walk(at: Vector3, delta: float, alive: bool) -> void:
	var moved: Vector3 = at - _last_position
	_last_position = at
	moved.y = 0.0
	var distance: float = moved.length()
	if distance > STRIDE:
		distance = 0.0  # 生き返りなどの瞬間移動
	pose.walk_phase = fmod(pose.walk_phase + distance / STRIDE * PI, TAU)
	var speed: float = distance / delta if delta > 0.0 else 0.0
	var target_walk: float = clampf(speed / FULL_WALK_SPEED, 0.0, 1.0) if alive else 0.0
	pose.walk_amount = lerpf(target_walk, pose.walk_amount, exp(-delta / WALK_SMOOTH_TIME))


## 撃たれた瞬間などに、体全体を赤く光らせる。
func _set_flash(amount: float) -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("flash", amount)


## 光らせる色を変える (初めは赤)。
func _set_flash_color(color: Color) -> void:
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("flash_color", color)


## 計算した姿勢を関節に当てはめる。size は身長の倍率、width は横幅の倍率、head は頭の大きさの倍率。
func _apply_pose(yaw: float, size: float, width: float, head: float) -> void:
	_root.rotation = Vector3(pose.fall, yaw, 0.0)
	# 体全体を、身長と横幅の倍率で伸ばす (関節は横の軸まわりにしか回らないので、横幅だけ違ってもゆがまない)。
	_root.scale = Vector3(width * size, size, size)
	_head.scale = Vector3(head / width, head, head)
	_pelvis.position = Vector3(0.0, pose.hip_height, pose.hip_back)
	_torso.rotation.x = pose.torso_pitch
	_head.rotation.x = pose.head_pitch
	_arms.rotation.x = pose.arms_pitch
	for side: int in 2:
		_thighs[side].rotation.x = pose.thigh[side]
		_knees[side].rotation.x = pose.knee[side]
		var shoulder: Vector3 = SHOULDER * Vector3(1.0 if side == 0 else -1.0, 1.0, 1.0)
		var hand: Vector3 = pose.hands[side]
		# 腕の長さより遠い手は、届く所まで引き寄せる。
		var reach: float = UPPER_ARM + FOREARM
		if shoulder.distance_to(hand) > reach:
			hand = shoulder + (hand - shoulder).normalized() * reach
		var elbow: Vector3 = _elbow(shoulder, hand, 1.0 if side == 0 else -1.0)
		var parts: Array = _arm_parts[side]
		_place_segment(parts[0], shoulder, elbow)
		_place_segment(parts[1], elbow, hand)
		# 手は前腕の向きにそろえる (手に付けた物が腕の先を向くように)。
		var along: Vector3 = hand - elbow
		var up: Vector3 = Vector3.UP if absf(along.normalized().y) < 0.95 else Vector3.BACK
		(parts[2] as Node3D).transform = Transform3D(Basis.looking_at(along, up), hand)


## 肩と手の間の肘の位置。腕の長さが余る分だけ、下と外へ曲げる。
func _elbow(shoulder: Vector3, hand: Vector3, side: float) -> Vector3:
	var middle: Vector3 = (shoulder + hand) * 0.5
	var half: float = shoulder.distance_to(hand) * 0.5
	var arm_half: float = (UPPER_ARM + FOREARM) * 0.5
	var out: float = sqrt(maxf(arm_half * arm_half - half * half, 0.0))
	var along: Vector3 = (hand - shoulder).normalized()
	var bend: Vector3 = Vector3(side * 0.6, -1.0, 0.0)
	bend = (bend - along * bend.dot(along)).normalized()
	return middle + bend * out


## 長さのある箱を、a から b へ渡す。箱は z の向きに長い。
func _place_segment(node: Node3D, a: Vector3, b: Vector3) -> void:
	var direction: Vector3 = b - a
	var length: float = maxf(direction.length(), 0.01)
	var up: Vector3 = Vector3.UP if absf(direction.normalized().y) < 0.95 else Vector3.BACK
	node.transform = Transform3D(Basis.looking_at(direction, up), (a + b) * 0.5)
	node.scale = Vector3(1.0, 1.0, length)


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


## 部品を1つ足す。cylinder なら縦の円柱、sphere なら球を、size に合わせて伸ばす。
func _part(parent: Node3D, ramp: String, at: Vector3, size: Vector3, cylinder: bool = false, sphere: bool = false) -> MeshInstance3D:
	var mesh: PrimitiveMesh
	if sphere:
		var ball: SphereMesh = SphereMesh.new()
		ball.radial_segments = 10
		ball.rings = 6
		mesh = ball
	elif cylinder:
		var tube: CylinderMesh = CylinderMesh.new()
		tube.radial_segments = 8
		tube.rings = 1
		tube.height = 1.0
		mesh = tube
	else:
		mesh = BoxMesh.new()
	mesh.material = _material(ramp)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	instance.position = at
	# 球と円柱は大きさ 1 の物を伸ばす (箱は size をそのまま大きさにする)。
	if sphere or cylinder:
		instance.scale = size
	else:
		(mesh as BoxMesh).size = Vector3(size.x, size.y, 1.0) if size.z == 1.0 else size
	return instance


func _material(ramp: String) -> ShaderMaterial:
	for material: ShaderMaterial in _materials:
		if material.get_meta("ramp") == ramp:
			return material
	var made: ShaderMaterial = ToonPalette.make_material(ramp)
	made.set_meta("ramp", ramp)
	_materials.append(made)
	return made
