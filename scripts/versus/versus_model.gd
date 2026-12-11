class_name VersusModel
extends Node3D
## 対戦で、他の人から見える立体の体 (作業服を着たマネキン人形)。箱、円柱、球を関節でつないで組み立て、
## 姿勢は BodyPose で計算する。歩く、しゃがむ、上下を見る、撃つ、殴る、蹴る、倒れる。自分の体は自分には見せない。

const HURT_TIME: float = 0.12
## 生き返った直後の守りの間、点滅する間隔 (秒)
const BLINK_TIME: float = 0.1
## 歩幅 (m)。この距離を進むと、歩きの周期が半分進む
const STRIDE: float = 0.7
## これより速いと、歩きの強さが最大になる (m/s)
const FULL_WALK_SPEED: float = 5.0
## 歩きの強さが追いつく時間 (秒)
const WALK_SMOOTH_TIME: float = 0.08
## 倒れるのにかかる時間 (秒)
const DOWN_TIME: float = 0.4
## 撃った反動が戻る時間、殴る・蹴るの動きの長さ (秒)
const RECOIL_TIME: float = 0.1
const PUNCH_TIME: float = 0.25
const KICK_TIME: float = 0.4
## 床の銃の絵の 1m あたりのドット (tools/generate_guns.gd と同じ)。持っている銃の長さを、この絵の幅から決める
const WORLD_PIXELS_PER_METER: float = 60.0
## これより長い銃は、肩に当てて両手で構える
const LONG_GUN: float = 0.5
## 腕の太さと、肩の位置 (肩の中心から)
const ARM_WIDTH: float = 0.09
const SHOULDER: Vector3 = Vector3(0.21, 0.0, 0.0)
const UPPER_ARM: float = 0.28
const FOREARM: float = 0.27

var pose: BodyPose = BodyPose.new()

var _player: Player
var _materials: Array[ShaderMaterial] = []
var _hurt_left: float = 0.0
var _down_time: float = 0.0
var _recoil_left: float = 0.0
var _punch_left: float = 0.0
var _kick_left: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
## 見せている銃。他の人の画面では持ち替えが届かないので、最後に撃った銃を持たせる
var _shown_gun: WeaponSettings
var _shown_holstered: bool = false
## 立った体の高さ。体 (Player) の準備は、このノードより後に終わるので、最初の描画で読む。
var _stand_height: float = 0.0
## 見せているキャラクター。null なら標準の体
var _character: CharacterSettings

var _root: Node3D
var _pelvis: Node3D
var _torso: Node3D
var _head: Node3D
var _arms: Node3D
var _gun: Node3D
var _thighs: Array[Node3D] = []
var _knees: Array[Node3D] = []
## 腕の部品 [上腕, 前腕, 手]。[右, 左]
var _arm_parts: Array[Array] = []


func _ready() -> void:
	_player = owner as Player
	_character = _player.character
	_build()
	_player.damaged.connect(func() -> void: _hurt_left = HURT_TIME)
	# 体 (Player) と銃の準備は、このノードより後に終わる。
	if not _player.is_node_ready():
		await _player.ready
	var weapon: Weapon = _player.weapon
	weapon.loadout_changed.connect(_on_loadout_changed)
	weapon.fire_shown.connect(_on_fire_shown)
	_on_loadout_changed()
	_last_position = _player.global_position


func _process(delta: float) -> void:
	# 生き返った直後で守られている間は、点滅して他の人に知らせる。
	var blink_off: bool = _player.is_protected() and int(Time.get_ticks_msec() / (BLINK_TIME * 1000.0)) % 2 == 1
	visible = not _player.local and not blink_off
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	var flash: float = 1.0 if _hurt_left > 0.0 else 0.0
	for material: ShaderMaterial in _materials:
		material.set_shader_parameter("flash", flash)
	# 歩き: 進んだ距離で周期を進める (通信で届いた位置の動きにも合う)。
	var moved: Vector3 = _player.global_position - _last_position
	_last_position = _player.global_position
	moved.y = 0.0
	var distance: float = moved.length()
	if distance > STRIDE:
		distance = 0.0  # 生き返りなどの瞬間移動
	pose.walk_phase = fmod(pose.walk_phase + distance / STRIDE * PI, TAU)
	var speed: float = distance / delta if delta > 0.0 else 0.0
	var target_walk: float = clampf(speed / FULL_WALK_SPEED, 0.0, 1.0) if _player.health > 0 else 0.0
	pose.walk_amount = lerpf(target_walk, pose.walk_amount, exp(-delta / WALK_SMOOTH_TIME))
	if _player.health > 0:
		_down_time = 0.0
	else:
		_down_time += delta
	_recoil_left = maxf(_recoil_left - delta, 0.0)
	_punch_left = maxf(_punch_left - delta, 0.0)
	_kick_left = maxf(_kick_left - delta, 0.0)
	pose.head_height = _player.head_height() / _size()
	if _stand_height <= 0.0:
		_stand_height = _player.body_height()
	pose.crouch = clampf(inverse_lerp(_stand_height, _player.settings.crouch_height, _player.body_height()), 0.0, 1.0)
	pose.pitch = _player.pitch
	pose.down = _down_time / DOWN_TIME
	pose.holstered = _shown_holstered
	pose.gun_reach = minf(_gun_length() * 0.3, 0.3) if _gun_length() > LONG_GUN else 0.0
	pose.recoil = _recoil_left / RECOIL_TIME
	pose.punch = 1.0 - _punch_left / PUNCH_TIME if _punch_left > 0.0 else 0.0
	pose.kick = 1.0 - _kick_left / KICK_TIME if _kick_left > 0.0 else 0.0
	pose.solve()
	_apply()


## 姿勢を関節に当てはめる。
func _apply() -> void:
	_root.rotation = Vector3(pose.fall, _player.yaw, 0.0)
	# 体全体を、身長と横幅の倍率で伸ばす (関節は横の軸まわりにしか回らないので、横幅だけ違ってもゆがまない)。
	var size: float = _size()
	var width: float = _character.width_scale if _character else 1.0
	var head: float = _character.head_scale if _character else 1.0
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
		(parts[2] as Node3D).position = hand
	_gun.visible = not pose.holstered
	_gun.position = pose.hands[0]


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


func _on_loadout_changed() -> void:
	_shown_gun = _player.weapon.settings
	_shown_holstered = _player.weapon.holstered
	_build_gun()


## 手に持っている物を見せる (通信で届いた物)。gun が null なら銃をしまって拳を構える。
func show_held(gun: WeaponSettings) -> void:
	if gun == null:
		_shown_holstered = true
		return
	_shown_holstered = false
	if gun != _shown_gun:
		_shown_gun = gun
		_build_gun()


## 撃った、殴った、蹴った様子を見せる。gun が null なら素手の技。
func _on_fire_shown(gun: WeaponSettings, melee: Weapon.Melee) -> void:
	if gun == null:
		_shown_holstered = true
		if melee == Weapon.Melee.KICK:
			_kick_left = KICK_TIME
		else:
			_punch_left = PUNCH_TIME
		return
	_shown_holstered = false
	if gun != _shown_gun:
		_shown_gun = gun
		_build_gun()
	_recoil_left = RECOIL_TIME


## 見せている銃の長さ (m)。床の銃の絵の幅から決める。
func _gun_length() -> float:
	if _shown_gun == null or _shown_gun.world_texture == null:
		return 0.25
	return _shown_gun.world_texture.get_width() / WORLD_PIXELS_PER_METER


# --- 組み立て -----------------------------------------------------------


func _build() -> void:
	var look: CharacterSettings.Look = _character.look if _character else CharacterSettings.Look.RUNNER
	var top: String = _ramp("top")
	var bottom: String = _ramp("bottom")
	var skin: String = _ramp("skin")
	var accent: String = _ramp("accent")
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
		_part(knee, _ramp("shoe"), Vector3(0.0, -BodyPose.SHIN - BodyPose.FOOT * 0.5, -0.04), Vector3(0.13, BodyPose.FOOT, 0.25))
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
	var forearm: String = accent if look == CharacterSettings.Look.BRUISER else top
	for side: int in 2:
		var upper: Node3D = _part(_arms, top, Vector3.ZERO, Vector3(ARM_WIDTH, ARM_WIDTH, 1.0))
		var lower: Node3D = _part(_arms, forearm, Vector3.ZERO, Vector3(ARM_WIDTH * 0.9, ARM_WIDTH * 0.9, 1.0))
		var hand: Node3D = _part(_arms, skin, Vector3.ZERO, Vector3(0.08, 0.09, 0.09))
		_arm_parts.append([upper, lower, hand])
	_gun = _joint(_arms, Vector3.ZERO)
	_decorate(look, top, bottom, skin, accent)


## キャラクターごとの飾り。遠くからでも形で見分けられるようにする。
func _decorate(look: CharacterSettings.Look, top: String, bottom: String, skin: String, accent: String) -> void:
	var chest: float = BodyPose.TORSO * 0.55
	match look:
		CharacterSettings.Look.RUNNER:
			# 運び屋: フードと、目を覆う光るバイザー、小さな背負い袋。
			_part(_head, top, Vector3(0.0, 0.04, 0.035), Vector3(0.25, 0.25, 0.22))
			_part(_head, accent, Vector3(0.0, 0.02, -0.112), Vector3(0.2, 0.045, 0.03))
			_part(_torso, bottom, Vector3(0.0, chest + 0.04, 0.15), Vector3(0.28, 0.3, 0.1))
		CharacterSettings.Look.BRUISER:
			# 用心棒: 大きな肩当てと金属の腕、とさか頭、あご。
			for x: float in [-0.25, 0.25]:
				_part(_arms, accent, Vector3(x, 0.04, 0.0), Vector3(0.18, 0.13, 0.22))
			_part(_head, top, Vector3(0.0, 0.13, 0.0), Vector3(0.04, 0.08, 0.22))
			_part(_head, skin, Vector3(0.0, -0.08, -0.06), Vector3(0.16, 0.08, 0.1))
			_eyes(skin)
			_part(_pelvis, "black", Vector3(0.0, 0.1, 0.0), Vector3(0.36, 0.05, 0.22))
		CharacterSettings.Look.GLITCH:
			# 小柄なハッカー: 大きなヘッドホン、光る目、アンテナの付いた背負い物。
			for x: float in [-0.12, 0.12]:
				_part(_head, "black", Vector3(x, 0.0, 0.0), Vector3(0.05, 0.12, 0.12))
			_part(_head, accent, Vector3(0.0, 0.14, 0.0), Vector3(0.26, 0.03, 0.04))
			_eyes(accent)
			_part(_torso, "black", Vector3(0.0, chest, 0.15), Vector3(0.3, 0.34, 0.1))
			_part(_torso, accent, Vector3(0.1, chest + 0.32, 0.17), Vector3(0.02, 0.3, 0.02))
		CharacterSettings.Look.VIPER:
			# 刀使い: 長いコートの裾、光るマスクとマフラー、背中の刀。
			_part(_pelvis, top, Vector3(0.0, -0.22, 0.1), Vector3(0.38, 0.5, 0.04))
			_part(_head, accent, Vector3(0.0, -0.05, -0.1), Vector3(0.2, 0.08, 0.05))
			_part(_torso, accent, Vector3(0.08, BodyPose.TORSO - 0.12, 0.13), Vector3(0.06, 0.3, 0.03))
			_eyes(skin)
			_part(_torso, "metal", Vector3(0.0, chest, 0.14), Vector3(0.03, 0.75, 0.03)).rotation.z = 0.6
			_part(_torso, accent, Vector3(-0.17, chest + 0.26, 0.14), Vector3(0.04, 0.1, 0.04)).rotation.z = 0.6
		CharacterSettings.Look.MEDIC:
			# 闇医者: 白衣の裾、ゴーグル、腕章と胸の線 (十字は使わない)、医療用の背負い物。
			_part(_pelvis, top, Vector3(0.0, -0.18, 0.02), Vector3(0.4, 0.4, 0.25))
			_part(_head, accent, Vector3(0.0, 0.03, -0.11), Vector3(0.2, 0.05, 0.04))
			_part(_torso, accent, Vector3(0.0, chest + 0.1, -0.118), Vector3(0.3, 0.03, 0.01))
			_part(_torso, bottom, Vector3(0.0, chest, 0.15), Vector3(0.3, 0.3, 0.1))
			_part(_torso, accent, Vector3(0.0, chest + 0.1, 0.205), Vector3(0.1, 0.04, 0.01))
			for x: float in [-0.23, 0.23]:
				_part(_arms, accent, Vector3(x, -0.06, 0.0), Vector3(0.1, 0.04, 0.1))
		CharacterSettings.Look.ANDROID:
			# 警備用の機械人形: 光る一本線のバイザー、胸の光る線、関節の黒い継ぎ目。
			_part(_head, accent, Vector3(0.0, 0.02, -0.112), Vector3(0.17, 0.025, 0.03))
			_part(_head, "black", Vector3(0.0, -0.06, -0.09), Vector3(0.1, 0.02, 0.04))
			_part(_torso, accent, Vector3(0.0, chest, -0.118), Vector3(0.04, 0.24, 0.01))
			_part(_pelvis, "black", Vector3(0.0, 0.11, 0.0), Vector3(0.3, 0.04, 0.18))
			for x: float in [-0.13, 0.13]:
				_part(_head, "black", Vector3(x, 0.02, 0.0), Vector3(0.02, 0.06, 0.06))


## 目を2つ描く (顔の前の小さな箱)。
func _eyes(ramp: String) -> void:
	var color: String = "black" if ramp == _ramp("skin") else ramp
	for x: float in [-0.05, 0.05]:
		_part(_head, color, Vector3(x, 0.02, -0.112), Vector3(0.035, 0.025, 0.01))


## 部位の色の段階の名前 (キャラクターの設定から)。キャラクターがなければ標準の色。
func _ramp(part: String) -> String:
	if _character == null:
		return {"top": "teal", "bottom": "navy", "skin": "skin", "shoe": "black", "accent": "glow_cyan"}[part]
	match part:
		"top":
			return _character.top_ramp
		"bottom":
			return _character.bottom_ramp
		"skin":
			return _character.skin_ramp
		"shoe":
			return _character.shoe_ramp
	return _character.accent_ramp


## 持っている銃を作り直す。床の銃の絵の幅で長さを決め、長い銃には銃床を付ける。
func _build_gun() -> void:
	if _gun == null:
		return
	for child: Node in _gun.get_children():
		child.queue_free()
	var length: float = _gun_length()
	if length > LONG_GUN:
		# 右手で握りを持ち、前へ機関部と銃身、後ろへ銃床を肩まで伸ばす。
		_part(_gun, "metal", Vector3(0.0, 0.03, -length * 0.25), Vector3(0.05, 0.08, length * 0.4))
		_part(_gun, "black", Vector3(0.0, 0.04, -length * 0.62), Vector3(0.025, 0.025, length * 0.36))
		_part(_gun, "wood", Vector3(0.0, 0.0, length * 0.12), Vector3(0.045, 0.09, length * 0.3))
	else:
		_part(_gun, "metal", Vector3(0.0, 0.04, -length * 0.35), Vector3(0.04, 0.06, length * 0.75))
	_part(_gun, "black", Vector3(0.0, -0.02, 0.0), Vector3(0.035, 0.08, 0.04))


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


## 頭の中心の、世界での位置 (当たり判定の頭と合っているかを確かめるため)。
func head_center() -> Vector3:
	return _head.global_position


## 身長の倍率。
func _size() -> float:
	return _character.body_scale if _character else 1.0
