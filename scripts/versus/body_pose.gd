class_name BodyPose
extends RefCounted
## 立体の体の姿勢を、体の状態から計算する。描画のノードから切り離して、テストできるようにする。
## 向きは体の向き (前が -z、右が +x、上が +y)。角度はラジアン。
## x 軸まわりの回転は、正なら前 (-z) を上へ向ける (Godot のカメラの上下の向きと同じ)。

## 体の寸法 (m)
const THIGH: float = 0.44
const SHIN: float = 0.44
## 足首から床までの高さ (靴の厚み)
const FOOT: float = 0.05
## 腰の関節から首の付け根までの長さ
const TORSO: float = 0.55
## 首の付け根から頭の中心までの高さ。頭は中心を軸に回す
const NECK: float = 0.13
## 首の付け根から肩の高さまでの下がり
const SHOULDER_DROP: float = 0.07
## しゃがんだときに胴を前へ傾ける角度
const CROUCH_LEAN: float = deg_to_rad(35.0)
## 歩くときに腿を振る最大の角度
const WALK_SWING: float = deg_to_rad(32.0)
## 頭が上下の向きについていく割合 (残りは腕と銃が受け持つ)
const HEAD_FOLLOW: float = 0.7
## 倒れたときに、足元を軸に後ろへ倒れる角度
const DOWN_ANGLE: float = deg_to_rad(90.0)
## 構えた手の位置 (肩の高さの中心から、前が -z)。[右手, 左手]
const HANDGUN_HANDS: Array[Vector3] = [Vector3(0.06, -0.06, -0.42), Vector3(0.0, -0.08, -0.4)]
## 長い銃を構えた手の位置。左手は gun_reach だけ、さらに前へ出す
const LONG_GUN_HANDS: Array[Vector3] = [Vector3(0.1, -0.06, -0.2), Vector3(0.0, -0.09, -0.24)]
const FIST_HANDS: Array[Vector3] = [Vector3(0.13, 0.04, -0.28), Vector3(-0.13, 0.04, -0.28)]
## 倒れたときの手の位置 (腕を体の横へ下ろす)
const DOWN_HANDS: Array[Vector3] = [Vector3(0.26, -0.5, 0.05), Vector3(-0.26, -0.5, 0.05)]
## 殴った右手の位置
const PUNCH_HAND: Vector3 = Vector3(0.05, 0.04, -0.62)
## 撃った反動で手が下がる量 (m) と、跳ね上がる角度
const RECOIL_BACK: float = 0.06
const RECOIL_RISE: float = deg_to_rad(10.0)
## キックで右の腿を上げる角度
const KICK_LIFT: float = deg_to_rad(85.0)

## 体の状態 (入力)
## 頭の中心の高さ (当たり判定の頭と同じ高さ)
var head_height: float = 1.6
## しゃがみの割合 (0: 立つ、1: しゃがむ)
var crouch: float = 0.0
## 見ている上下の向き
var pitch: float = 0.0
## 歩きの周期の位置 (ラジアン) と、歩きの強さ (0〜1)
var walk_phase: float = 0.0
var walk_amount: float = 0.0
## 倒れる進み具合 (0: 立っている、1: 倒れ終わった)
var down: float = 0.0
## 銃をしまっているか
var holstered: bool = false
## 長い銃を構えたときの、左手を前へ出す量 (m)。拳銃なら 0。腕が届く所まで (肩の中心から 0.6 m ほど)
var gun_reach: float = 0.0
## 撃った反動の残り (0〜1)、殴る・蹴るの進み具合 (0〜1、0 なら振っていない)
var recoil: float = 0.0
var punch: float = 0.0
var kick: float = 0.0
## 手の位置を決め打ちにするとき [右手, 左手] (1人用の敵の構え)。空なら、銃か拳の構えから決める
var custom_hands: Array[Vector3] = []

## 計算した姿勢 (出力)
## 腰の関節の高さ
var hip_height: float = 0.0
## 腰を後ろ (+z) へ引く量。しゃがんで胴を前へ傾けても、頭が足元の真上に残るようにする
var hip_back: float = 0.0
## 胴の傾き (負で前へ傾く)
var torso_pitch: float = 0.0
## 胴から見た頭と、腕 (肩の中心) の上下の向き
var head_pitch: float = 0.0
var arms_pitch: float = 0.0
## 腿の角度 (正で前へ上げる) と、腿から見たすねの角度 (負で後ろへ曲げる)。[右, 左]
var thigh: Array[float] = [0.0, 0.0]
var knee: Array[float] = [0.0, 0.0]
## 肩の中心から見た手の位置。[右手, 左手]
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
## 足元を軸に、体全体を後ろへ倒す角度
var fall: float = 0.0


## 入力から姿勢を計算する。
func solve() -> void:
	var lean: float = CROUCH_LEAN * clampf(crouch, 0.0, 1.0)
	torso_pitch = -lean
	# 頭の中心が当たり判定と同じ高さで真上に来るように、腰の高さと、腰を後ろへ引く量を決める。
	hip_height = head_height - (TORSO + NECK) * cos(lean)
	hip_back = (TORSO + NECK) * sin(lean)
	head_pitch = pitch * HEAD_FOLLOW + lean
	arms_pitch = pitch + lean + RECOIL_RISE * recoil
	# 脚: 腰から床までの長さに合わせて膝を曲げる (腿とすねは同じ長さ)。
	var reach: float = clampf(hip_height - FOOT, 0.2, THIGH + SHIN - 0.001)
	var bend: float = acos(reach / (THIGH + SHIN))
	var swing: float = WALK_SWING * clampf(walk_amount, 0.0, 1.0)
	for side: int in 2:
		var phase: float = walk_phase + PI * side
		thigh[side] = bend + sin(phase) * swing
		knee[side] = -bend * 2.0 - maxf(cos(phase), 0.0) * swing * 1.2
	if kick > 0.0:
		var lift: float = sin(kick * PI)
		thigh[0] = lerpf(thigh[0], KICK_LIFT, lift)
		knee[0] = lerpf(knee[0], 0.0, lift)
	# 腕: 決め打ちの手か、銃を両手で構えるか、拳を構える。
	if custom_hands.size() == 2:
		hands = [custom_hands[0], custom_hands[1]]
	elif holstered:
		hands = [FIST_HANDS[0], FIST_HANDS[1]]
		if punch > 0.0:
			hands[0] = FIST_HANDS[0].lerp(PUNCH_HAND, sin(punch * PI))
	else:
		hands = [HANDGUN_HANDS[0], HANDGUN_HANDS[1]]
		if gun_reach > 0.0:
			# 長い銃は肩に当てて構えるので、右手を手前に寄せ、左手で前を支える。
			hands = [LONG_GUN_HANDS[0], LONG_GUN_HANDS[1] + Vector3(0.0, 0.0, -gun_reach)]
	var back: Vector3 = Vector3(0.0, 0.0, RECOIL_BACK * recoil)
	hands[0] += back
	hands[1] += back
	var falling: float = ease(clampf(down, 0.0, 1.0), 2.0)
	fall = DOWN_ANGLE * falling
	# 倒れるにつれて、腕を体の横へ下ろす。
	for side: int in 2:
		hands[side] = hands[side].lerp(DOWN_HANDS[side], falling)


## 足の裏の高さ (腰の高さと脚の角度から)。[右, 左]。立っていれば床 (0) に着く。
func foot_height(side: int) -> float:
	var knee_y: float = hip_height - THIGH * cos(thigh[side])
	return knee_y - SHIN * cos(thigh[side] + knee[side]) - FOOT


## 頭の中心の高さ (腰の高さと胴の傾きから)。
func solved_head_height() -> float:
	return hip_height + (TORSO + NECK) * cos(torso_pitch)
