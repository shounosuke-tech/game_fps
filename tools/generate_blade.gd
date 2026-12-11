extends SceneTree
## 対戦の技「抜刀」で手に持つ刀の、手元のドット絵を作る。作り方は tools/generate_guns.gd の素手と同じ
## (箱と円柱で組んだ立体 tools/gun_model.gd を、目の位置から描く)。右手で握った絵を作る。
## 実行: GODOT --headless --path . -s tools/generate_blade.gd
##
## 作る物 (assets/sprites/guns/blade_view.png): 320x180 を横に4枚 (構え、振りかぶり、振り抜く途中、振り抜いた後)

const GunModel = preload("res://tools/gun_model.gd")
const DIR: String = "res://assets/sprites/guns/"
const W: int = 320
const H: int = 180
## 縦の視野 70 度の焦点距離 (ドット)。tools/generate_guns.gd と同じ
const FOCAL: float = 128.5
const NEAR: float = 0.09
## 刃の長さと幅 (m)
const BLADE_LENGTH: float = 0.72
const BLADE_WIDTH: float = 0.03
## 腕の付け根 (画面の右下の外)
const SHOULDER: Vector3 = Vector3(-0.05, -0.4, 0.3)

## 絵ごとの [右手の位置, 刃の向き, 刃の面のひねり (度)]。位置と向きは目から見て x が前、y が上、z が右 (m)。
## ひねりが 0 なら刃の面が目の方を向き、刃先 (光る筋) は刃の向きから見て時計回りの側になる
const POSES: Array = [
	# 構え: 右下で、刃を左上へ立てる
	[Vector3(0.3, -0.15, 0.13), Vector3(0.5, 1.0, -0.35), 35.0],
	# 振りかぶり: 右上へ引き上げ、刃を右後ろへ倒す
	[Vector3(0.28, -0.03, 0.17), Vector3(0.1, 0.7, 0.75), 200.0],
	# 振り抜く途中: 画面の中ほどを右から左へ横に払う
	[Vector3(0.32, -0.09, 0.1), Vector3(0.45, 0.08, -1.0), 180.0],
	# 振り抜いた後: 左下へ下ろす
	[Vector3(0.3, -0.12, -0.02), Vector3(0.55, -0.3, -1.0), 160.0],
]
## 振り抜く途中の絵に描く、刃の残像の向き (前の向きとの間)
const SMEAR_STEPS: Array[float] = [0.3, 0.45, 0.6, 0.75, 0.88]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var sheet: Image = Image.create_empty(W * POSES.size(), H, false, Image.FORMAT_RGBA8)
	var camera: Transform3D = GunModel.place(Vector3.ZERO, Vector3.ZERO)
	for i: int in POSES.size():
		var m: GunModel = GunModel.new()
		var pose: Array = POSES[i]
		if i == 2:
			# 振りかぶった向きから今の向きまでの間に、光る刃先の残像を残す。
			var from: Array = POSES[1]
			for step: float in SMEAR_STEPS:
				var hand: Vector3 = (from[0] as Vector3).lerp(pose[0], step)
				var direction: Vector3 = (from[1] as Vector3).normalized().slerp((pose[1] as Vector3).normalized(), step)
				_smear(m, hand, direction, pose[2])
		_katana(m, pose[0], pose[1], pose[2])
		_arm(m, pose[0])
		m.near = NEAR
		var image: Image = m.render(W, H, camera, FOCAL)
		sheet.blit_rect(image, Rect2i(0, 0, W, H), Vector2i(W * i, 0))
	sheet.save_png(DIR + "blade_view.png")
	print("blade: written ", DIR, "blade_view.png")
	quit()


## 刃の向き direction と、刃の面のひねり twist (度) から、刀の置き方 (x が刃先、y が峰) を決める。
static func _frame(hand: Vector3, direction: Vector3, twist: float) -> Transform3D:
	var x: Vector3 = direction.normalized()
	# 目から刀への向きと刃の向きの両方に直角な向きを峰にすると、刃の面が目の方を向く。
	var y: Vector3 = hand.normalized().cross(x).normalized().rotated(x, deg_to_rad(twist))
	return Transform3D(Basis(x, y, x.cross(y)), hand)


## 右手で握った刀。柄 (黒い巻き)、鍔 (真鍮)、刃 (銀) と、刃先の光る筋 (水色)。
func _katana(m: GunModel, hand: Vector3, direction: Vector3, twist: float) -> void:
	m.frame = _frame(hand, direction, twist)
	# 柄と、巻いた紐の筋、柄頭
	m.box("black", Vector3(-0.07, 0.0, 0.0), Vector3(0.24, 0.032, 0.026))
	for i: int in 3:
		m.box("metal", Vector3(-0.15 + i * 0.05, 0.0, 0.0), Vector3(0.008, 0.035, 0.029))
	m.box("silver", Vector3(-0.195, 0.0, 0.0), Vector3(0.016, 0.036, 0.03))
	# 鍔
	m.cylinder("brass", Vector3(0.055, 0.0, 0.0), 0.012, 0.036)
	# 刃と、刃先の光る筋。先は斜めに落とす。
	var middle: float = 0.065 + BLADE_LENGTH * 0.5
	m.box("silver", Vector3(middle, 0.0, 0.0), Vector3(BLADE_LENGTH, BLADE_WIDTH, 0.007))
	m.box("glow_cyan", Vector3(middle, -BLADE_WIDTH * 0.5 - 0.002, 0.0), Vector3(BLADE_LENGTH, 0.005, 0.005))
	m.box("silver", Vector3(0.065 + BLADE_LENGTH + 0.012, 0.004, 0.0), Vector3(0.034, 0.022, 0.007), Vector3(0, 0, -30))
	# 柄を握る右手 (手袋): 指を巻いた所と、上に出る親指
	m.box("glove", Vector3(-0.005, -0.004, 0.0), Vector3(0.095, 0.05, 0.062))
	for i: int in 4:
		m.box("glove", Vector3(0.03 - i * 0.022, -0.006, 0.034), Vector3(0.019, 0.046, 0.012))
	m.box("glove", Vector3(0.03, 0.02, -0.02), Vector3(0.034, 0.018, 0.02))
	m.at(Vector3.ZERO)


## 振っている刃の残像 (光る筋だけ)。
func _smear(m: GunModel, hand: Vector3, direction: Vector3, twist: float) -> void:
	m.frame = _frame(hand, direction, twist)
	m.box("glow_cyan", Vector3(0.065 + BLADE_LENGTH * 0.6, 0.0, 0.0), Vector3(BLADE_LENGTH * 0.8, 0.008, 0.004))
	m.at(Vector3.ZERO)


## 右手から画面の右下の外へ伸びる腕 (袖)。
func _arm(m: GunModel, hand: Vector3) -> void:
	var along: Vector3 = (SHOULDER - hand)
	var x: Vector3 = along.normalized()
	var helper: Vector3 = Vector3.UP if absf(x.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var y: Vector3 = (helper - x * helper.dot(x)).normalized()
	m.frame = Transform3D(Basis(x, y, x.cross(y)), hand)
	m.box("black", Vector3(0.06, 0.0, 0.0), Vector3(0.02, 0.062, 0.07))
	m.box("glove", Vector3(0.07 + along.length() * 0.5, 0.0, 0.0), Vector3(along.length(), 0.056, 0.066))
	m.at(Vector3.ZERO)
