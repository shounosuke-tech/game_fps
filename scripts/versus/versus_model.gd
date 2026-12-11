class_name VersusModel
extends ToonFigure
## 対戦で、他の人から見える立体の体 (選んだキャラクター)。骨組みは ToonFigure で組み立て、
## 姿勢は BodyPose で計算する。歩く、しゃがむ、上下を見る、撃つ、殴る、蹴る、倒れる。自分の体は自分には見せない。

const HURT_TIME: float = 0.12
## 撃たれた瞬間の色
const HURT_COLOR: Color = Color("e8433f")
## 技の効果が続いている間、体を技の色で光らせる強さ (基本と、揺れの幅) と、揺れの速さ (ラジアン/秒)
const GLOW_BASE: float = 0.35
const GLOW_PULSE: float = 0.15
const GLOW_SPEED: float = 8.0
## 生き返った直後の守りの間、点滅する間隔 (秒)
const BLINK_TIME: float = 0.1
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
## 刀 (技「抜刀」の間、素手の代わりに右手に持つ)。刃の長さ (m)、構えの前への傾きと、斬るときの振り始めと振り終わりの傾き (ラジアン、x と z)
const BLADE_LENGTH: float = 0.75
const BLADE_REST: Vector3 = Vector3(-0.5, 0.0, 0.15)
const BLADE_SWING_FROM: Vector3 = Vector3(0.3, 0.0, 0.6)
const BLADE_SWING_TO: Vector3 = Vector3(-2.0, 0.0, -0.7)

var _player: Player
var _hurt_left: float = 0.0
var _down_time: float = 0.0
var _recoil_left: float = 0.0
var _punch_left: float = 0.0
var _kick_left: float = 0.0
## 見せている銃
var _shown_gun: WeaponSettings
var _shown_holstered: bool = false
## 立った体の高さ。体 (Player) の準備は、このノードより後に終わるので、最初の描画で読む。
var _stand_height: float = 0.0
## 見せているキャラクター。null なら標準の体
var _character: CharacterSettings
var _gun: Node3D
var _blade: Node3D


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
	_show_flash()
	_advance_walk(_player.global_position, delta, _player.health > 0)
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
	var width: float = _character.width_scale if _character else 1.0
	var head: float = _character.head_scale if _character else 1.0
	_apply_pose(_player.yaw, _size(), width, head)
	_gun.visible = not pose.holstered
	_gun.position = pose.hands[0]
	# 技「抜刀」の間は、素手の代わりに刀を握る。斬るときは上から振り下ろす。
	var blade_on: bool = pose.holstered and _player.abilities != null and _player.abilities.blade() != null
	_blade.visible = blade_on
	if blade_on:
		_blade.position = pose.hands[0]
		_blade.rotation = BLADE_REST if pose.punch <= 0.0 and pose.kick <= 0.0 else BLADE_SWING_FROM.lerp(BLADE_SWING_TO, maxf(pose.punch, pose.kick))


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
	var forearm: String = accent if look == CharacterSettings.Look.BRUISER else top
	_build_body(top, bottom, skin, _ramp("shoe"), forearm)
	_gun = _joint(_arms, Vector3.ZERO)
	_blade = _joint(_arms, Vector3.ZERO)
	_build_blade()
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


## 刀: 黒い柄、真鍮の鍔、銀の刃と光る刃先。手の所から上へ伸びる。
func _build_blade() -> void:
	_part(_blade, "black", Vector3(0.0, -0.04, 0.0), Vector3(0.035, 0.22, 0.035))
	_part(_blade, "glow_yellow", Vector3(0.0, 0.075, 0.0), Vector3(0.09, 0.015, 0.06))
	_part(_blade, "chrome", Vector3(0.0, 0.085 + BLADE_LENGTH * 0.5, 0.0), Vector3(0.012, BLADE_LENGTH, 0.045))
	_part(_blade, "glow_cyan", Vector3(0.0, 0.085 + BLADE_LENGTH * 0.5, -0.026), Vector3(0.008, BLADE_LENGTH, 0.008))


## 身長の倍率。
func _size() -> float:
	return _character.body_scale if _character else 1.0


## 撃たれた瞬間は赤く、技の効果が続いている間は技の色で、体を光らせる。
func _show_flash() -> void:
	var glow: Color = _player.abilities.glow_color() if _player.abilities else Color.TRANSPARENT
	if _hurt_left > 0.0:
		_set_flash_color(HURT_COLOR)
		_set_flash(1.0)
	elif glow.a > 0.0:
		_set_flash_color(glow)
		_set_flash(GLOW_BASE + GLOW_PULSE * sin(Time.get_ticks_msec() * 0.001 * GLOW_SPEED))
	else:
		_set_flash(0.0)
