extends SceneTree
## 対戦の銃と素手のドット絵を作る。箱と円柱で組んだ立体 (tools/gun_model.gd) を、決まった向きから描く。
## 右手で握った絵を作り、左利きの設定では画面の上で左右を反転して使う。
## 実行: GODOT --headless --path . -s tools/generate_guns.gd
##
## 作る物 (assets/sprites/guns/):
## - {銃}_view.png: 手元の絵 (銃は handgun、smg、rifle、shotgun、sniper、laser、ricochet、cutter、lmg)。320x180 を横に5枚 (構え、撃った瞬間、ポンプやボルト、リロードで弾倉を抜いた所、弾倉を入れる所)
## - {銃}_ads.png: のぞき込んだ絵。320x180 を1枚
## - {銃}_world.png: 床に置かれた横向きの絵
## - fists_view.png: 素手。320x180 を横に3枚 (構え、殴る、蹴る)
## - casing_brass.png、casing_shell.png: 薬莢 (回る4枚)
## 音 (assets/sounds/guns/): 発射音9種、ポンプ、ボルト、弾倉を抜く・入れる、遊底やレバーを引く、1発込める、殴る、蹴る
## 銃口と排莢口の画面での位置を表示するので、config/weapons/*.tres に写す。

const GunModel = preload("res://tools/gun_model.gd")
const DIR: String = "res://assets/sprites/guns/"
const W: int = 320
const H: int = 180
## 縦の視野 70 度の焦点距離 (ドット)
const FOCAL: float = 128.5
const FRAMES: Array[String] = ["idle", "fire", "cycle", "reload_out", "reload_in"]
## 床に置いた絵の、1m あたりのドット
const WORLD_SCALE: float = 60.0
## カメラにこれより近い所は描かない (m)。銃床などが目の前をふさがないようにする
const NEAR: float = 0.09


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	# 実行の後ろに銃の名前を付けると (-- lmg など)、その銃の絵だけを作る (音はいつも全部作る)。
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for gun: String in ["handgun", "smg", "rifle", "shotgun", "sniper", "laser", "ricochet", "cutter", "lmg"]:
		if only.is_empty() or gun in only:
			_make_gun(gun)
	_make_fists()
	_make_casings()
	_make_sounds()
	_make_spin_loop()
	quit()


# --- 銃ごとの置き方 -------------------------------------------------------


## 腰だめの置き方 [銃の原点の位置, 向き (左右, 上下, ひねり)]
func _hip(gun: String) -> Array:
	match gun:
		"handgun":
			return [Vector3(0.07, -0.085, -0.18), Vector3(12, 2, -8)]
		"smg":
			return [Vector3(0.11, -0.13, -0.3), Vector3(7, 2, -7)]
		"rifle":
			return [Vector3(0.115, -0.135, -0.32), Vector3(6, 2, -7)]
		"shotgun":
			return [Vector3(0.115, -0.135, -0.32), Vector3(6, 2, -7)]
		"sniper":
			return [Vector3(0.115, -0.15, -0.32), Vector3(6, 2, -7)]
		"laser":
			return [Vector3(0.115, -0.14, -0.32), Vector3(6, 2, -7)]
		"ricochet":
			return [Vector3(0.105, -0.135, -0.28), Vector3(7, 2, -7)]
		"cutter":
			return [Vector3(0.11, -0.13, -0.29), Vector3(7, 2, -7)]
		"lmg":
			return [Vector3(0.12, -0.15, -0.33), Vector3(6, 2, -7)]
	return []


## リロード中の置き方 (銃を左へ傾けて、下げる)
func _tilt(gun: String) -> Array:
	var hip: Array = _hip(gun)
	return [hip[0] + Vector3(-0.025, -0.02, 0.01), hip[1] + Vector3(10, 8, -30)]


## のぞき込んだときの照準の線の高さ (銃の原点から) と、目からの距離
func _ads(gun: String) -> Array:
	match gun:
		"handgun":
			return [0.054, 0.2]
		"smg":
			return [0.083, 0.13]
		"rifle":
			return [0.072, 0.12]
		"shotgun":
			return [0.066, 0.1]
		"sniper":
			return [0.085, 0.1]
		"laser":
			return [0.093, 0.12]
		"ricochet":
			return [0.092, 0.12]
		"cutter":
			return [0.092, 0.12]
		"lmg":
			return [0.093, 0.12]
	return []


## 銃口と排莢口 (銃の向きでの位置)
func _points(gun: String) -> Array:
	match gun:
		"handgun":
			return [Vector3(0.19, 0.034, 0), Vector3(0.06, 0.045, 0.012)]
		"smg":
			return [Vector3(0.36, 0.04, 0), Vector3(0.1, 0.05, 0.018)]
		"rifle":
			return [Vector3(0.6, 0.035, 0), Vector3(0.1, 0.045, 0.017)]
		"shotgun":
			return [Vector3(0.7, 0.05, 0), Vector3(0.08, 0.04, 0.017)]
		"sniper":
			return [Vector3(0.76, 0.03, 0), Vector3(0.07, 0.045, 0.017)]
		"laser":
			return [Vector3(0.5, 0.035, 0), Vector3(0.1, 0.05, 0.02)]
		"ricochet":
			return [Vector3(0.33, 0.035, 0), Vector3(0.1, 0.07, 0.025)]
		"cutter":
			return [Vector3(0.39, -0.05, 0), Vector3(0.1, 0.07, 0.025)]
		"lmg":
			return [Vector3(0.67, 0.04, 0), Vector3(0.12, 0.03, 0.025)]
	return []


func _make_gun(gun: String) -> void:
	var sheet: Image = Image.create_empty(W * FRAMES.size(), H, false, Image.FORMAT_RGBA8)
	for i: int in FRAMES.size():
		var frame: String = FRAMES[i]
		var pose: Array = _tilt(gun) if frame.begins_with("reload") else _hip(gun)
		var model: GunModel = _build(gun, frame, true)
		model.near = NEAR
		var image: Image = model.render(W, H, GunModel.place(pose[0], pose[1]), FOCAL)
		sheet.blit_rect(image, Rect2i(0, 0, W, H), Vector2i(W * i, 0))
	sheet.save_png(DIR + gun + "_view.png")
	var ads: Array = _ads(gun)
	var ads_place: Transform3D = GunModel.place(Vector3(0, -ads[0], -ads[1]), Vector3.ZERO)
	var ads_model: GunModel = _build(gun, "idle", true)
	ads_model.near = NEAR
	ads_model.render(W, H, ads_place, FOCAL).save_png(DIR + gun + "_ads.png")
	# 床の絵: 右側面を、銃口を右にして描く。
	var plain: GunModel = _build(gun, "idle", false)
	var length: float = _points(gun)[0].x
	var flat: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-length * 0.3, 0.0, 0.0))
	var world: Image = plain.render_flat(64, 24, flat, WORLD_SCALE)
	world = _crop(world)
	world.save_png(DIR + gun + "_world.png")
	var hip: Array = _hip(gun)
	var hip_place: Transform3D = GunModel.place(hip[0], hip[1])
	var points: Array = _points(gun)
	print("%s muzzle=%s eject=%s ads_muzzle=%s" % [
		gun,
		GunModel.project(points[0], W, H, hip_place, FOCAL).round(),
		GunModel.project(points[1], W, H, hip_place, FOCAL).round(),
		GunModel.project(points[0], W, H, ads_place, FOCAL).round(),
	])


## 絵のある所だけを切り出す (床の絵)。
func _crop(image: Image) -> Image:
	var used: Rect2i = image.get_used_rect()
	return image.get_region(used)


func _build(gun: String, frame: String, hands: bool) -> GunModel:
	match gun:
		"handgun":
			return _handgun(frame, hands)
		"smg":
			return _smg(frame, hands)
		"rifle":
			return _rifle(frame, hands)
		"shotgun":
			return _shotgun(frame, hands)
		"sniper":
			return _sniper(frame, hands)
		"laser":
			return _laser(frame, hands)
		"ricochet":
			return _ricochet(frame, hands)
		"cutter":
			return _cutter(frame, hands)
		"lmg":
			return _lmg(frame, hands)
	return GunModel.new()


# --- 手 -----------------------------------------------------------------


## 握りを握る右手と、カメラの方へ伸びる右腕。握りの向きで置く (m.at で握りの上端に合わせておく)。
func _right_hand(m: GunModel, grip_length: float) -> void:
	m.box("glove", Vector3(-0.016, -grip_length * 0.55, 0.004), Vector3(0.026, grip_length * 0.75, 0.036))
	for i: int in 3:
		m.box("glove", Vector3(0.024, -0.03 - i * 0.024, -0.002), Vector3(0.022, 0.022, 0.044))
	m.box("glove", Vector3(-0.1, -0.12, 0.035), Vector3(0.2, 0.06, 0.06), Vector3(0, 22, 28))


## 下から支える左手と、カメラの方へ伸びる左腕。center は手のひらの位置 (銃の向き)。
func _left_hand(m: GunModel, center: Vector3) -> void:
	m.at(center)
	m.box("glove", Vector3(0, -0.012, 0), Vector3(0.07, 0.03, 0.05))
	m.box("glove", Vector3(0.0, 0.01, -0.024), Vector3(0.06, 0.03, 0.014))
	m.box("glove", Vector3(-0.11, -0.07, -0.07), Vector3(0.24, 0.055, 0.055), Vector3(0, -38, 28))
	m.at(Vector3.ZERO)


# --- 銃 -----------------------------------------------------------------


## M1911 型の自動拳銃。撃つと遊底が下がる。弾が尽きると遊底が下がったまま止まる。
func _handgun(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	var slide: float = 0.03 if frame in ["fire", "cycle", "reload_out", "reload_in"] else 0.0
	m.at(Vector3(-slide, 0, 0))
	m.box("metal", Vector3(0.075, 0.032, 0), Vector3(0.215, 0.03, 0.024))
	for i: int in 5:
		m.box("black", Vector3(-0.025 + i * 0.006, 0.032, 0), Vector3(0.002, 0.024, 0.0262))
	m.box("black", Vector3(0.06, 0.036, 0.0115), Vector3(0.03, 0.012, 0.002))
	m.box("metal", Vector3(0.175, 0.05, 0), Vector3(0.006, 0.008, 0.004))
	m.box("metal", Vector3(-0.022, 0.05, 0), Vector3(0.007, 0.007, 0.012))
	m.at(Vector3.ZERO)
	m.cylinder("metal", Vector3(0.18 if slide == 0.0 else 0.17, 0.034, 0), 0.012, 0.009)
	m.cylinder("black", Vector3(0.186 if slide == 0.0 else 0.176, 0.034, 0), 0.002, 0.005)
	m.box("metal", Vector3(0.08, 0.009, 0), Vector3(0.17, 0.018, 0.022))
	m.box("metal", Vector3(0.035, -0.027, 0), Vector3(0.05, 0.006, 0.012))
	m.box("metal", Vector3(0.058, -0.012, 0), Vector3(0.006, 0.034, 0.012))
	m.box("black", Vector3(0.026, -0.01, 0), Vector3(0.005, 0.018, 0.006))
	m.box("metal", Vector3(-0.036, 0.004, 0), Vector3(0.022, 0.01, 0.02))
	m.box("metal", Vector3(-0.038, 0.034, 0), Vector3(0.008, 0.014, 0.008), Vector3(0, 0, 25))
	m.at(Vector3(-0.012, 0, 0), Vector3(0, 0, -18))
	m.box("metal", Vector3(0, -0.055, 0), Vector3(0.032, 0.11, 0.024))
	m.box("wood", Vector3(0.001, -0.058, 0), Vector3(0.026, 0.085, 0.029))
	if frame == "reload_out":
		pass
	elif frame == "reload_in":
		# 左手で新しい弾倉を下から押し込む。
		m.box("black", Vector3(0, -0.13, 0), Vector3(0.024, 0.04, 0.02))
		m.box("black", Vector3(0, -0.152, 0), Vector3(0.03, 0.006, 0.022))
	else:
		m.box("black", Vector3(0, -0.113, 0), Vector3(0.03, 0.006, 0.022))
	if hands:
		_right_hand(m, 0.11)
		m.at(Vector3.ZERO)
		m.box("glove", Vector3(0.03, 0.006, -0.02), Vector3(0.05, 0.016, 0.016))
		if frame == "reload_in":
			_left_hand(m, Vector3(-0.05, -0.17, -0.01))
		elif frame != "reload_out":
			m.at(Vector3(-0.012, 0, 0), Vector3(0, 0, -18))
			m.box("glove", Vector3(0.016, -0.062, -0.026), Vector3(0.05, 0.075, 0.03))
			m.box("glove", Vector3(-0.1, -0.13, -0.05), Vector3(0.2, 0.06, 0.06), Vector3(0, -18, 30))
			m.at(Vector3.ZERO)
			m.box("glove", Vector3(0.04, -0.012, -0.03), Vector3(0.045, 0.014, 0.014))
	m.at(Vector3.ZERO)
	return m


## MP5 型の短機関銃。
func _smg(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	# 本体と上の筒
	m.box("metal", Vector3(0.06, 0.035, 0), Vector3(0.26, 0.04, 0.032))
	m.cylinder("metal", Vector3(0.06, 0.052, 0), 0.26, 0.016)
	m.cylinder("metal", Vector3(0.21, 0.058, -0.004), 0.2, 0.008)
	var handle: float = 0.05 if frame == "cycle" else 0.0
	m.box("black", Vector3(0.25 - handle, 0.062, -0.02), Vector3(0.012, 0.008, 0.022))
	# 前の握りと銃身、照準
	m.box("black", Vector3(0.24, 0.028, 0), Vector3(0.13, 0.046, 0.044))
	for i: int in 4:
		m.box("metal", Vector3(0.195 + i * 0.03, 0.028, 0), Vector3(0.004, 0.03, 0.0445))
	m.cylinder("metal", Vector3(0.33, 0.04, 0), 0.06, 0.009)
	m.cylinder("black", Vector3(0.361, 0.04, 0), 0.002, 0.005)
	m.box("metal", Vector3(0.3, 0.072, 0), Vector3(0.014, 0.034, 0.018))
	m.box("metal", Vector3(0.3, 0.088, 0), Vector3(0.014, 0.006, 0.026))
	# 後ろの照準: 真ん中ののぞき穴から、前の照準が見える。
	m.box("metal", Vector3(-0.055, 0.068, 0), Vector3(0.024, 0.016, 0.026))
	for side: float in [-1.0, 1.0]:
		m.box("metal", Vector3(-0.055, 0.086, side * 0.009), Vector3(0.012, 0.02, 0.008))
	# 弾倉 (前へ曲がる)
	m.box("metal", Vector3(0.1, 0.005, 0), Vector3(0.04, 0.03, 0.03))
	if frame != "reload_out":
		var drop: float = 0.03 if frame == "reload_in" else 0.0
		m.box("black", Vector3(0.1, -0.04 - drop, 0), Vector3(0.03, 0.07, 0.02), Vector3(0, 0, 8))
		m.box("black", Vector3(0.11, -0.1 - drop, 0), Vector3(0.03, 0.06, 0.02), Vector3(0, 0, 18))
	# 引き金と握り
	m.box("black", Vector3(0.0, 0.005, 0), Vector3(0.08, 0.02, 0.03))
	m.box("black", Vector3(0.025, -0.025, 0), Vector3(0.05, 0.006, 0.014))
	m.box("black", Vector3(0.025, -0.012, 0), Vector3(0.005, 0.016, 0.006))
	# 銃床
	m.box("black", Vector3(-0.15, 0.03, 0), Vector3(0.18, 0.04, 0.034))
	m.box("black", Vector3(-0.25, 0.0, 0), Vector3(0.03, 0.12, 0.04))
	m.box("black", Vector3(-0.15, -0.025, 0), Vector3(0.18, 0.014, 0.03), Vector3(0, 0, -12))
	m.at(Vector3(-0.012, 0, 0), Vector3(0, 0, -15))
	m.box("black", Vector3(0, -0.05, 0), Vector3(0.032, 0.1, 0.03))
	if hands:
		_right_hand(m, 0.1)
		m.at(Vector3.ZERO)
		if frame == "reload_in":
			_left_hand(m, Vector3(0.1, -0.15, -0.005))
		elif frame != "reload_out":
			_left_hand(m, Vector3(0.24, -0.008, -0.005))
	m.at(Vector3.ZERO)
	return m


## AK 型の突撃銃。木の銃床と握り。
func _rifle(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	m.box("metal", Vector3(0.05, 0.03, 0), Vector3(0.26, 0.05, 0.032))
	m.cylinder("metal", Vector3(0.04, 0.05, 0), 0.24, 0.016)
	var handle: float = 0.06 if frame in ["fire", "cycle"] else 0.0
	m.box("metal", Vector3(0.14 - handle, 0.045, 0.02), Vector3(0.02, 0.012, 0.016))
	# 後ろの照準: U字の切り欠き。
	m.box("metal", Vector3(0.19, 0.064, 0), Vector3(0.03, 0.01, 0.024))
	for side: float in [-1.0, 1.0]:
		m.box("metal", Vector3(0.19, 0.072, side * 0.008), Vector3(0.012, 0.01, 0.008))
	# 木の被筒、ガスの筒、銃身
	m.box("wood", Vector3(0.27, 0.018, 0), Vector3(0.16, 0.045, 0.042))
	m.box("wood", Vector3(0.27, 0.056, 0), Vector3(0.12, 0.022, 0.03))
	m.cylinder("metal", Vector3(0.38, 0.058, 0), 0.08, 0.009)
	m.cylinder("metal", Vector3(0.47, 0.035, 0), 0.2, 0.0085)
	m.box("metal", Vector3(0.55, 0.058, 0), Vector3(0.014, 0.04, 0.014))
	m.box("metal", Vector3(0.36, 0.045, 0), Vector3(0.02, 0.03, 0.02))
	m.cylinder("black", Vector3(0.585, 0.035, 0), 0.03, 0.011)
	# 曲がった弾倉
	if frame != "reload_out":
		var drop: float = 0.03 if frame == "reload_in" else 0.0
		m.box("metal", Vector3(0.11, -0.03 - drop, 0), Vector3(0.042, 0.06, 0.024), Vector3(0, 0, 6))
		m.box("metal", Vector3(0.125, -0.085 - drop, 0), Vector3(0.042, 0.06, 0.024), Vector3(0, 0, 18))
		m.box("metal", Vector3(0.15, -0.135 - drop, 0), Vector3(0.042, 0.055, 0.024), Vector3(0, 0, 30))
	# 引き金
	m.box("metal", Vector3(0.03, -0.012, 0), Vector3(0.06, 0.006, 0.014))
	m.box("black", Vector3(0.03, -0.003, 0), Vector3(0.005, 0.016, 0.006))
	# 銃床
	m.box("wood", Vector3(-0.2, 0.005, 0), Vector3(0.25, 0.05, 0.035), Vector3(0, 0, 8))
	m.box("wood", Vector3(-0.27, -0.035, 0), Vector3(0.12, 0.05, 0.035), Vector3(0, 0, 8))
	m.box("metal", Vector3(-0.33, -0.02, 0), Vector3(0.01, 0.1, 0.038), Vector3(0, 0, 8))
	m.at(Vector3(-0.015, 0, 0), Vector3(0, 0, -20))
	m.box("wood", Vector3(0, -0.045, 0), Vector3(0.03, 0.09, 0.03))
	if hands:
		_right_hand(m, 0.09)
		m.at(Vector3.ZERO)
		if frame == "reload_in":
			_left_hand(m, Vector3(0.16, -0.19, -0.005))
		elif frame != "reload_out":
			_left_hand(m, Vector3(0.27, -0.01, -0.005))
	m.at(Vector3.ZERO)
	return m


## M249 型の軽機関銃。箱の弾倉から弾帯で送る。上に持ち手、銃身の下にたたんだ二脚。
## 撃つと槓桿が下がる。リロードは箱の弾倉を外して、付け替える。
func _lmg(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	# 機関部と、上の給弾口のふた、後ろの照準
	m.box("black", Vector3(0.06, 0.03, 0), Vector3(0.3, 0.06, 0.042))
	var cover_up: float = 6.0 if frame.begins_with("reload") else 0.0
	m.box("metal", Vector3(0.08, 0.068, 0), Vector3(0.18, 0.018, 0.046), Vector3(0, 0, cover_up))
	m.box("metal", Vector3(-0.005, 0.084, 0), Vector3(0.02, 0.018, 0.02))
	# 持ち手
	m.box("black", Vector3(0.26, 0.105, 0), Vector3(0.1, 0.012, 0.014))
	for x: float in [0.22, 0.3]:
		m.box("black", Vector3(x, 0.085, 0), Vector3(0.012, 0.03, 0.012))
	# 被筒、銃身、消炎器、前の照準
	m.box("metal", Vector3(0.3, 0.035, 0), Vector3(0.18, 0.05, 0.05))
	m.cylinder("metal", Vector3(0.52, 0.04, 0), 0.26, 0.013)
	m.cylinder("black", Vector3(0.65, 0.04, 0), 0.04, 0.017)
	m.box("metal", Vector3(0.6, 0.068, 0), Vector3(0.012, 0.042, 0.012))
	# たたんだ二脚
	for side: float in [-1.0, 1.0]:
		m.box("black", Vector3(0.5, 0.015, side * 0.012), Vector3(0.2, 0.01, 0.008))
	# 槓桿 (撃つと下がる)
	var handle: float = 0.05 if frame in ["fire", "cycle"] else 0.0
	m.box("metal", Vector3(0.2 - handle, 0.03, 0.026), Vector3(0.025, 0.012, 0.014))
	# 箱の弾倉と、そこから給弾口へ上がる弾帯 (真鍮)
	if frame != "reload_out":
		var drop: float = 0.05 if frame == "reload_in" else 0.0
		m.box("black", Vector3(0.1, -0.06 - drop, -0.012), Vector3(0.11, 0.1, 0.07))
		m.box("metal", Vector3(0.1, -0.012 - drop, -0.012), Vector3(0.115, 0.008, 0.075))
		if frame != "reload_in":
			for i: int in 4:
				m.box("brass", Vector3(0.065 + i * 0.022, 0.004, -0.03), Vector3(0.012, 0.03, 0.01))
	# 引き金、銃床
	m.box("metal", Vector3(-0.02, -0.012, 0), Vector3(0.05, 0.006, 0.014))
	m.box("black", Vector3(-0.02, -0.003, 0), Vector3(0.005, 0.016, 0.006))
	m.box("black", Vector3(-0.2, 0.02, 0), Vector3(0.22, 0.06, 0.035))
	m.box("black", Vector3(-0.28, -0.02, 0), Vector3(0.08, 0.07, 0.035))
	m.box("metal", Vector3(-0.32, 0.0, 0), Vector3(0.012, 0.1, 0.038))
	# 握り
	m.at(Vector3(-0.055, 0, 0), Vector3(0, 0, -20))
	m.box("black", Vector3(0, -0.045, 0), Vector3(0.03, 0.09, 0.03))
	if hands:
		_right_hand(m, 0.09)
		m.at(Vector3.ZERO)
		if frame == "reload_in":
			_left_hand(m, Vector3(0.1, -0.2, -0.01))
		elif frame != "reload_out":
			_left_hand(m, Vector3(0.3, -0.01, -0.005))
	m.at(Vector3.ZERO)
	return m


## ポンプ式の散弾銃。撃った後にポンプを引く。リロードは1発ずつ下から込める。
func _shotgun(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	m.box("metal", Vector3(0.05, 0.03, 0), Vector3(0.2, 0.06, 0.034))
	m.box("black", Vector3(0.06, 0.035, 0.0165), Vector3(0.06, 0.02, 0.002))
	m.cylinder("metal", Vector3(0.42, 0.05, 0), 0.56, 0.011)
	m.cylinder("black", Vector3(0.701, 0.05, 0), 0.002, 0.007)
	m.cylinder("metal", Vector3(0.36, 0.018, 0), 0.44, 0.012)
	m.box("brass", Vector3(0.69, 0.064, 0), Vector3(0.006, 0.006, 0.006))
	# ポンプ (前の握り)
	var pump: float = 0.08 if frame == "cycle" else 0.0
	m.at(Vector3(-pump, 0, 0))
	m.cylinder("wood", Vector3(0.26, 0.02, 0), 0.16, 0.022)
	for i: int in 6:
		m.cylinder("black", Vector3(0.2 + i * 0.024, 0.02, 0), 0.004, 0.0222)
	if hands and frame not in ["reload_out", "reload_in"]:
		_left_hand(m, Vector3(0.26, -0.012, -0.005))
	m.at(Vector3.ZERO)
	# 引き金と銃床
	m.box("metal", Vector3(0.0, -0.01, 0), Vector3(0.06, 0.006, 0.014))
	m.box("black", Vector3(0.0, 0.0, 0), Vector3(0.005, 0.016, 0.006))
	m.box("wood", Vector3(-0.1, 0.005, 0), Vector3(0.12, 0.045, 0.034), Vector3(0, 0, 12))
	m.box("wood", Vector3(-0.25, -0.02, 0), Vector3(0.22, 0.075, 0.04), Vector3(0, 0, 6))
	m.box("black", Vector3(-0.365, -0.032, 0), Vector3(0.02, 0.085, 0.042), Vector3(0, 0, 6))
	if hands:
		m.at(Vector3(-0.05, 0.0, 0), Vector3(0, 0, -35))
		_right_hand(m, 0.07)
		m.at(Vector3.ZERO)
		if frame == "reload_in":
			# 左手で赤い弾を、下の込め口へ押し込む。
			m.cylinder("shell", Vector3(0.09, -0.005, 0), 0.05, 0.01)
			m.cylinder("brass", Vector3(0.06, -0.005, 0), 0.012, 0.0105)
			_left_hand(m, Vector3(0.05, -0.04, -0.005))
		elif frame == "reload_out":
			m.cylinder("shell", Vector3(0.06, -0.06, -0.01), 0.05, 0.01, Vector3(0, 0, 20))
			m.cylinder("brass", Vector3(0.035, -0.07, -0.01), 0.012, 0.0105, Vector3(0, 0, 20))
			_left_hand(m, Vector3(0.04, -0.09, -0.01))
	m.at(Vector3.ZERO)
	return m


## ボルトアクション式の狙撃銃 (スコープ付き)。撃った後にボルトを引く。
func _sniper(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	m.cylinder("metal", Vector3(0.05, 0.03, 0), 0.2, 0.017)
	m.cylinder("metal", Vector3(0.3, 0.03, 0), 0.3, 0.011)
	m.cylinder("metal", Vector3(0.6, 0.03, 0), 0.32, 0.0085)
	m.cylinder("black", Vector3(0.761, 0.03, 0), 0.002, 0.005)
	# ボルト: 開くと、取っ手が上がって後ろへ下がる。
	var open: bool = frame in ["cycle", "reload_out", "reload_in"]
	var back: float = 0.06 if open else 0.0
	m.cylinder("metal", Vector3(-0.04 - back, 0.03, 0), 0.06, 0.013)
	if open:
		m.cylinder("metal", Vector3(-0.03 - back, 0.06, 0.012), 0.04, 0.005, Vector3(0, 0, 90))
		m.box("black", Vector3(-0.03 - back, 0.085, 0.012), Vector3(0.016, 0.016, 0.016))
	else:
		m.cylinder("metal", Vector3(-0.03, 0.025, 0.035), 0.04, 0.005, Vector3(0, 90, 0))
		m.box("black", Vector3(-0.03, 0.02, 0.058), Vector3(0.016, 0.016, 0.016))
	# スコープ
	m.cylinder("black", Vector3(0.06, 0.085, 0), 0.3, 0.013)
	m.cylinder("black", Vector3(0.24, 0.085, 0), 0.07, 0.02)
	m.cylinder("black", Vector3(-0.11, 0.085, 0), 0.05, 0.018)
	m.cylinder("lens", Vector3(-0.136, 0.085, 0), 0.002, 0.015)
	m.cylinder("lens", Vector3(0.276, 0.085, 0), 0.002, 0.017)
	m.cylinder("black", Vector3(0.06, 0.105, 0), 0.02, 0.008, Vector3(0, 0, 90))
	m.cylinder("black", Vector3(0.06, 0.085, -0.02), 0.02, 0.008, Vector3(0, 90, 0))
	m.box("metal", Vector3(0.0, 0.062, 0), Vector3(0.014, 0.03, 0.02))
	m.box("metal", Vector3(0.13, 0.062, 0), Vector3(0.014, 0.03, 0.02))
	# 木の銃床
	m.box("wood", Vector3(0.3, 0.008, 0), Vector3(0.4, 0.045, 0.04))
	m.box("wood", Vector3(0.04, 0.005, 0), Vector3(0.22, 0.042, 0.042))
	m.box("metal", Vector3(0.06, -0.02, 0), Vector3(0.07, 0.006, 0.032))
	m.box("metal", Vector3(-0.01, -0.025, 0), Vector3(0.05, 0.006, 0.014))
	m.box("black", Vector3(-0.01, -0.015, 0), Vector3(0.005, 0.016, 0.006))
	m.box("wood", Vector3(-0.09, -0.015, 0), Vector3(0.1, 0.04, 0.034), Vector3(0, 0, 20))
	m.box("wood", Vector3(-0.25, -0.03, 0), Vector3(0.26, 0.075, 0.04), Vector3(0, 0, 5))
	m.box("black", Vector3(-0.385, -0.042, 0), Vector3(0.02, 0.085, 0.042), Vector3(0, 0, 5))
	if hands:
		m.at(Vector3(-0.06, 0.0, 0), Vector3(0, 0, -35))
		_right_hand(m, 0.07)
		m.at(Vector3.ZERO)
		if frame == "reload_in":
			m.cylinder("brass", Vector3(0.0, 0.05, -0.005), 0.06, 0.006, Vector3(0, 0, -10))
			_left_hand(m, Vector3(-0.02, 0.01, -0.02))
		elif frame != "reload_out":
			_left_hand(m, Vector3(0.3, -0.02, -0.005))
	m.at(Vector3.ZERO)
	return m


# --- 素手 ---------------------------------------------------------------


## 握った拳と、カメラの方へ伸びる腕。拳の向きで、x が指の付け根の向き、y が手の甲の向き、z が親指と反対の側。
## degrees は (拳の軸のひねり, 内側へ向ける角度, 上へ向ける角度)。
## side は右手なら 1、左手なら -1 (親指の側を反対にする)。
## 指4本は、付け根の関節、曲げた中ほど、握り込んだ先の3つに分けて、指の間に線が出るようにする。
## 未来の銃: レーザー。銀の本体、銃身に水色に光る輪、下に光る電池。弾倉はなく、リロードしない。
func _laser(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	m.box("metal", Vector3(0.08, 0.035, 0), Vector3(0.34, 0.06, 0.04))
	m.box("silver", Vector3(0.18, 0.066, 0), Vector3(0.1, 0.004, 0.03))
	m.box("black", Vector3(0.08, 0.035, 0.021), Vector3(0.26, 0.012, 0.002))
	m.box("black", Vector3(0.05, 0.07, 0), Vector3(0.2, 0.01, 0.024))
	# 光の照準器: 枠ののぞき窓の奥に赤い点
	m.box("black", Vector3(0.03, 0.078, 0), Vector3(0.05, 0.006, 0.032))
	for side: float in [-1.0, 1.0]:
		m.box("black", Vector3(0.03, 0.094, side * 0.014), Vector3(0.05, 0.028, 0.004))
	m.box("black", Vector3(0.03, 0.11, 0), Vector3(0.05, 0.004, 0.032))
	m.box("glow_red", Vector3(0.056, 0.093, 0), Vector3(0.002, 0.004, 0.004))
	# 銃身の覆いと、光る輪、先の発光口
	m.cylinder("metal", Vector3(0.37, 0.035, 0), 0.24, 0.022)
	for i: int in 4:
		m.cylinder("glow_cyan", Vector3(0.28 + i * 0.05, 0.035, 0), 0.012, 0.026)
	var glow: float = 0.022 if frame == "fire" else 0.016
	m.cylinder("glow_cyan", Vector3(0.495, 0.035, 0), 0.012, glow)
	# 電池: 黒い箱に光る窓
	m.box("black", Vector3(0.12, -0.015, 0), Vector3(0.07, 0.05, 0.036))
	m.box("glow_cyan", Vector3(0.12, -0.012, 0), Vector3(0.05, 0.012, 0.038))
	# 引き金、握り、銃床
	m.box("black", Vector3(0.025, -0.012, 0), Vector3(0.05, 0.006, 0.014))
	m.box("black", Vector3(0.025, -0.003, 0), Vector3(0.005, 0.016, 0.006))
	m.box("black", Vector3(-0.16, 0.03, 0), Vector3(0.2, 0.05, 0.034))
	m.box("black", Vector3(-0.26, 0.005, 0), Vector3(0.03, 0.1, 0.04))
	m.at(Vector3(-0.012, 0, 0), Vector3(0, 0, -15))
	m.box("black", Vector3(0, -0.05, 0), Vector3(0.032, 0.1, 0.03))
	if hands:
		_right_hand(m, 0.1)
		m.at(Vector3.ZERO)
		if frame not in ["reload_out", "reload_in"]:
			_left_hand(m, Vector3(0.31, 0.0, -0.005))
	m.at(Vector3.ZERO)
	return m


## 未来の銃: 跳ね返る弾。太く短い本体、円盤の発射口、桃色に光る電池の弾倉。
func _ricochet(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	m.box("black", Vector3(0.07, 0.035, 0), Vector3(0.24, 0.07, 0.05))
	m.box("metal", Vector3(0.07, 0.075, 0), Vector3(0.2, 0.012, 0.04))
	m.box("glow_pink", Vector3(0.13, 0.035, 0.026), Vector3(0.08, 0.008, 0.002))
	# 照準: 後ろの切り欠きと、先が光る前の柱
	for side: float in [-1.0, 1.0]:
		m.box("silver", Vector3(-0.03, 0.09, side * 0.009), Vector3(0.014, 0.02, 0.008))
	m.box("silver", Vector3(0.17, 0.087, 0), Vector3(0.012, 0.014, 0.006))
	m.box("glow_pink", Vector3(0.17, 0.0955, 0), Vector3(0.012, 0.003, 0.006))
	# 太い銃身と、円盤の発射口
	m.cylinder("metal", Vector3(0.25, 0.035, 0), 0.12, 0.026)
	var disc: float = 0.036 if frame == "fire" else 0.03
	m.cylinder("glow_pink", Vector3(0.316, 0.035, 0), 0.01, disc)
	m.cylinder("black", Vector3(0.322, 0.035, 0), 0.004, 0.014)
	# 電池の弾倉
	m.box("black", Vector3(0.11, -0.003, 0), Vector3(0.05, 0.016, 0.04))
	if frame != "reload_out":
		var drop: float = 0.03 if frame == "reload_in" else 0.0
		m.box("glow_pink", Vector3(0.11, -0.04 - drop, 0), Vector3(0.036, 0.06, 0.03))
		m.box("black", Vector3(0.11, -0.073 - drop, 0), Vector3(0.042, 0.01, 0.034))
	# 引き金、握り、銃床
	m.box("black", Vector3(0.025, -0.012, 0), Vector3(0.05, 0.006, 0.014))
	m.box("black", Vector3(0.025, -0.003, 0), Vector3(0.005, 0.016, 0.006))
	m.box("metal", Vector3(-0.12, 0.03, 0), Vector3(0.14, 0.05, 0.04))
	m.box("black", Vector3(-0.2, 0.01, 0), Vector3(0.03, 0.09, 0.044))
	m.at(Vector3(-0.012, 0, 0), Vector3(0, 0, -15))
	m.box("black", Vector3(0, -0.05, 0), Vector3(0.032, 0.1, 0.03))
	if hands:
		_right_hand(m, 0.1)
		m.at(Vector3.ZERO)
		if frame == "reload_in":
			_left_hand(m, Vector3(0.11, -0.15, -0.005))
		elif frame != "reload_out":
			_left_hand(m, Vector3(0.22, -0.005, -0.005))
	m.at(Vector3.ZERO)
	return m


## 未来の銃: 回転する刃。銃身の下に、歯の付いた丸い刃を2枚重ねる。撃った絵では歯を半分ずらし、交互に見せて回って見せる。
func _cutter(frame: String, hands: bool) -> GunModel:
	var m: GunModel = GunModel.new()
	m.box("metal", Vector3(0.07, 0.035, 0), Vector3(0.24, 0.07, 0.05))
	m.box("black", Vector3(0.06, 0.075, 0), Vector3(0.18, 0.012, 0.036))
	m.box("glow_red", Vector3(0.12, 0.035, 0.026), Vector3(0.1, 0.008, 0.002))
	# 照準: 後ろの切り欠きと、先が光る前の柱
	for side: float in [-1.0, 1.0]:
		m.box("silver", Vector3(-0.03, 0.09, side * 0.009), Vector3(0.014, 0.02, 0.008))
	m.box("silver", Vector3(0.17, 0.087, 0), Vector3(0.012, 0.014, 0.006))
	m.box("glow_red", Vector3(0.17, 0.0955, 0), Vector3(0.012, 0.003, 0.006))
	# 刃を回す筒 (回る音の元) と、刃の軸
	m.cylinder("metal", Vector3(0.24, -0.01, 0), 0.12, 0.034)
	for i: int in 3:
		m.cylinder("glow_red", Vector3(0.2 + i * 0.03, -0.01, 0), 0.008, 0.037)
	m.cylinder("black", Vector3(0.34, -0.05, 0), 0.09, 0.012)
	# 歯の付いた刃を2枚。撃つたびに歯の位置を半分ずらす
	var turn: float = 22.5 if frame == "fire" else 0.0
	for blade: int in 2:
		var x: float = 0.35 + blade * 0.03
		var radius: float = 0.085 - blade * 0.012
		m.cylinder("silver", Vector3(x, -0.05, 0), 0.005, radius)
		for tooth: int in 8:
			var degrees: float = tooth * 45.0 + turn + blade * 11.25
			var angle: float = deg_to_rad(degrees)
			var at: Vector3 = Vector3(x, -0.05 + cos(angle) * radius, sin(angle) * radius)
			m.box("silver", at, Vector3(0.006, 0.022, 0.014), Vector3(degrees, 0, 0))
	m.cylinder("glow_red", Vector3(0.385, -0.05, 0), 0.006, 0.018)
	# 電池の弾倉
	m.box("black", Vector3(0.1, -0.003, 0), Vector3(0.05, 0.016, 0.04))
	if frame != "reload_out":
		var drop: float = 0.03 if frame == "reload_in" else 0.0
		m.box("glow_red", Vector3(0.1, -0.04 - drop, 0), Vector3(0.036, 0.06, 0.03))
		m.box("black", Vector3(0.1, -0.073 - drop, 0), Vector3(0.042, 0.01, 0.034))
	# 引き金、握り、銃床
	m.box("black", Vector3(0.025, -0.012, 0), Vector3(0.05, 0.006, 0.014))
	m.box("black", Vector3(0.025, -0.003, 0), Vector3(0.005, 0.016, 0.006))
	m.box("metal", Vector3(-0.12, 0.03, 0), Vector3(0.14, 0.05, 0.04))
	m.box("black", Vector3(-0.2, 0.01, 0), Vector3(0.03, 0.09, 0.044))
	m.at(Vector3(-0.012, 0, 0), Vector3(0, 0, -15))
	m.box("black", Vector3(0, -0.05, 0), Vector3(0.032, 0.1, 0.03))
	if hands:
		_right_hand(m, 0.1)
		m.at(Vector3.ZERO)
		if frame == "reload_in":
			_left_hand(m, Vector3(0.1, -0.15, -0.005))
		elif frame != "reload_out":
			# 刃の筒の上の握り
			m.box("black", Vector3(0.22, 0.06, 0), Vector3(0.03, 0.04, 0.012))
			_left_hand(m, Vector3(0.2, -0.05, -0.005))
	m.at(Vector3.ZERO)
	return m


func _fist(m: GunModel, center: Vector3, degrees: Vector3, side: float) -> void:
	# 拳の軸でひねり (x)、上へ向け (z)、内側へ向ける (y) の順に回す。
	var turn: Basis = Basis(Vector3.UP, deg_to_rad(degrees.y)) * Basis(Vector3.BACK, deg_to_rad(degrees.z)) * Basis(Vector3.RIGHT, deg_to_rad(degrees.x))
	m.frame = Transform3D(turn, center)
	# 手の甲と手のひら
	m.box("glove", Vector3(-0.005, 0.0, 0.0), Vector3(0.07, 0.05, 0.078))
	for i: int in 4:
		var z: float = (0.03 - i * 0.02) * side
		var length: float = 0.026 - absf(i - 1.2) * 0.003
		# 付け根の関節 (拳の正面の出っ張り)
		m.box("glove", Vector3(0.042, 0.012, z), Vector3(length, 0.034, 0.0185))
		# 曲げた中ほど
		m.box("glove", Vector3(0.042, -0.024, z), Vector3(0.022, 0.03, 0.0185))
		# 手のひらへ握り込んだ指先
		m.box("glove", Vector3(0.022, -0.04, z), Vector3(0.024, 0.016, 0.0185))
	# 親指: 付け根から、指の中ほどの前へ横に回す。
	m.box("glove", Vector3(0.012, -0.022, -0.042 * side), Vector3(0.04, 0.026, 0.02), Vector3(0, 20 * side, 0))
	m.box("glove", Vector3(0.056, -0.03, -0.024 * side), Vector3(0.018, 0.018, 0.04))
	# 手首の袖口と腕
	m.box("black", Vector3(-0.046, -0.002, 0.0), Vector3(0.016, 0.06, 0.082))
	m.box("glove", Vector3(-0.2, -0.004, 0.0), Vector3(0.3, 0.056, 0.068))
	m.at(Vector3.ZERO)


## 構えた右の拳の [位置, 回転 (度)]。親指を上にした縦の拳で、手のひらが画面の中央を向く
const FIST_GUARD_AT: Array = [Vector3(0.2, -0.065, 0.1), Vector3(10, 45, 25)]
## 殴った右の拳
const FIST_PUNCH_AT: Array = [Vector3(0.3, -0.035, 0.035), Vector3(-10, 15, 25)]



## 構えた右の拳の置き方。蹴るときは、足が見えるように両手を広げて下げる。
func _guard(frame: int) -> Array:
	if frame == 2:
		return [FIST_GUARD_AT[0] + Vector3(0.0, -0.025, 0.04), FIST_GUARD_AT[1]]
	return FIST_GUARD_AT

func _make_fists() -> void:
	var sheet: Image = Image.create_empty(W * 3, H, false, Image.FORMAT_RGBA8)
	var camera: Transform3D = GunModel.place(Vector3.ZERO, Vector3.ZERO)
	for i: int in 3:
		var m: GunModel = GunModel.new()
		if i == 1:
			# 右の拳を画面の中央へ突き出す (手の甲を上にひねる)。
			_fist(m, FIST_PUNCH_AT[0], FIST_PUNCH_AT[1], 1.0)
		else:
			_fist(m, _guard(i)[0], _guard(i)[1], 1.0)
		# 左の拳は構えたまま (右の拳を左右反転した置き方)。
		_fist(m, _guard(i)[0] * Vector3(1, 1, -1), _guard(i)[1] * Vector3(-1, -1, 1), -1.0)
		if i == 2:
			# 足を下から前へ突き出す。靴の甲と靴底、ズボンの脚。
			m.at(Vector3(0.34, -0.13, 0.0), Vector3(0, 0, 35))
			m.box("black", Vector3(0.02, 0.0, 0), Vector3(0.2, 0.06, 0.09))
			m.cylinder("black", Vector3(0.12, -0.005, 0), 0.03, 0.045, Vector3(90, 0, 0))
			m.box("wood", Vector3(0.03, -0.036, 0), Vector3(0.25, 0.014, 0.096))
			m.box("black", Vector3(-0.05, 0.05, 0), Vector3(0.08, 0.06, 0.085))
			m.box("metal", Vector3(-0.2, 0.04, 0), Vector3(0.26, 0.1, 0.11))
			m.at(Vector3.ZERO)
		m.near = NEAR
		var image: Image = m.render(W, H, camera, FOCAL)
		sheet.blit_rect(image, Rect2i(0, 0, W, H), Vector2i(W * i, 0))
	sheet.save_png(DIR + "fists_view.png")


# --- 薬莢 ---------------------------------------------------------------


## 回る薬莢 (4枚)。真鍮の小さな物と、赤い散弾の物。
func _make_casings() -> void:
	for kind: String in ["brass", "shell"]:
		var length: float = 0.05 if kind == "shell" else 0.025
		var radius: float = 0.01 if kind == "shell" else 0.005
		var size: int = 10 if kind == "shell" else 6
		var sheet: Image = Image.create_empty(size * 4, size, false, Image.FORMAT_RGBA8)
		for i: int in 4:
			var m: GunModel = GunModel.new()
			m.at(Vector3.ZERO, Vector3(0, 0, i * 45.0))
			m.cylinder("shell" if kind == "shell" else "brass", Vector3(0.0, 0, 0), length, radius)
			if kind == "shell":
				m.cylinder("brass", Vector3(-length * 0.4, 0, 0), length * 0.25, radius * 1.05)
			var flat: Transform3D = Transform3D(Basis.from_euler(Vector3(0.4, 0.6, 0)), Vector3.ZERO)
			var image: Image = m.render_flat(size, size, flat, (size - 2) / (length * 1.1))
			sheet.blit_rect(image, Rect2i(0, 0, size, size), Vector2i(size * i, 0))
		sheet.save_png(DIR + "casing_%s.png" % kind)


# --- 音 -----------------------------------------------------------------

const SOUND_DIR: String = "res://assets/sounds/guns/"
const RATE: int = 22050


## 層を重ねた音を作る。層は [始まり (秒), 長さ, 始めの高さ (Hz), 終わりの高さ, 雑音の割合, 雑音のこもり (0〜1、小さいほどこもる), 減衰の速さ, 音量]。
## echo は [遅れ (秒), 音量] (残響のこだま)。
func _mix(file: String, layers: Array, echo: Array = []) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = file.hash()
	var length: float = 0.0
	for layer: Array in layers:
		length = maxf(length, layer[0] + layer[1])
	if not echo.is_empty():
		length += echo[0]
	var count: int = int(length * RATE) + 1
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for layer: Array in layers:
		var start: int = int(layer[0] * RATE)
		var size: int = int(layer[1] * RATE)
		var phase: float = 0.0
		var filtered: float = 0.0
		for i: int in size:
			var t: float = float(i) / RATE
			var progress: float = float(i) / size
			phase += lerpf(layer[2], layer[3], progress) / RATE
			filtered += layer[5] * (random.randf_range(-1.0, 1.0) - filtered)
			var tone: float = sin(phase * TAU)
			var envelope: float = exp(-t * layer[6]) * minf(1.0, i / 30.0) * minf(1.0, (size - i) / 60.0)
			samples[start + i] += lerpf(tone, filtered * 2.0, layer[4]) * envelope * layer[7]
	if not echo.is_empty():
		var delay: int = int(echo[0] * RATE)
		for i: int in range(count - 1, delay - 1, -1):
			samples[i] += samples[i - delay] * echo[1]
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		data.encode_s16(i * 2, int(tanh(samples[i] * 1.2) * 30000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.save_to_wav(SOUND_DIR + file + ".wav")


## 金属が当たる短い音の層。
func _click(at: float, pitch: float, volume: float) -> Array:
	return [
		[at, 0.03, pitch, pitch * 0.9, 0.75, 0.7, 160.0, volume],
		[at, 0.05, pitch * 0.5, pitch * 0.45, 0.2, 0.5, 90.0, volume * 0.5],
	]


## 金属がこすれる音の層。
func _scrape(at: float, length: float, volume: float) -> Array:
	return [[at, length, 900.0, 700.0, 0.9, 0.35, 12.0, volume]]


func _make_sounds() -> void:
	DirAccess.make_dir_recursive_absolute(SOUND_DIR)
	# 発射音: 鋭い立ち上がり、銃ごとの太さ、こもった残り。
	_mix("shoot_handgun", [
		[0.0, 0.012, 3000.0, 3000.0, 1.0, 0.9, 200.0, 0.9],
		[0.0, 0.2, 170.0, 55.0, 0.6, 0.25, 22.0, 1.0],
		[0.01, 0.45, 0.0, 0.0, 1.0, 0.06, 8.0, 0.45],
	])
	_mix("shoot_smg", [
		[0.0, 0.01, 3200.0, 3200.0, 1.0, 0.9, 220.0, 0.7],
		[0.0, 0.12, 210.0, 80.0, 0.7, 0.3, 35.0, 0.85],
		[0.005, 0.25, 0.0, 0.0, 1.0, 0.08, 14.0, 0.35],
	])
	_mix("shoot_rifle", [
		[0.0, 0.015, 2500.0, 2500.0, 1.0, 1.0, 150.0, 1.0],
		[0.0, 0.22, 130.0, 45.0, 0.65, 0.22, 18.0, 1.0],
		[0.01, 0.5, 0.0, 0.0, 1.0, 0.05, 7.0, 0.5],
	])
	_mix("shoot_shotgun", [
		[0.0, 0.015, 2000.0, 2000.0, 1.0, 1.0, 150.0, 0.9],
		[0.0, 0.35, 95.0, 35.0, 0.7, 0.15, 10.0, 1.1],
		[0.02, 0.7, 0.0, 0.0, 1.0, 0.04, 5.0, 0.6],
	])
	_mix("shoot_sniper", [
		[0.0, 0.02, 2800.0, 2800.0, 1.0, 1.0, 120.0, 1.1],
		[0.0, 0.3, 140.0, 40.0, 0.65, 0.2, 14.0, 1.0],
		[0.01, 0.9, 0.0, 0.0, 1.0, 0.035, 4.0, 0.6],
	], [0.18, 0.3])
	# 軽機関銃: 小銃より太く低い音
	_mix("shoot_lmg", [
		[0.0, 0.015, 2200.0, 2200.0, 1.0, 1.0, 150.0, 1.0],
		[0.0, 0.24, 110.0, 40.0, 0.65, 0.2, 16.0, 1.1],
		[0.01, 0.5, 0.0, 0.0, 1.0, 0.05, 7.0, 0.5],
	])
	# 未来の銃: レーザーは高い音から下がる光線の音、跳ね返る弾は低い音から上がる「ぽん」。熱くなりすぎると、空気が抜ける音
	_mix("shoot_laser", [
		[0.0, 0.1, 2600.0, 700.0, 0.08, 0.5, 22.0, 0.8],
		[0.0, 0.07, 1300.0, 350.0, 0.15, 0.5, 30.0, 0.5],
		[0.0, 0.01, 0.0, 0.0, 1.0, 0.9, 200.0, 0.4],
	])
	_mix("shoot_ricochet", [
		[0.0, 0.012, 2200.0, 2200.0, 1.0, 0.9, 200.0, 0.7],
		[0.0, 0.16, 500.0, 1500.0, 0.1, 0.4, 18.0, 0.9],
		[0.0, 0.18, 110.0, 50.0, 0.5, 0.2, 25.0, 0.8],
	], [0.09, 0.35])
	# 回転する刃: 削るような低いうなりと、金属をこする高い音。速く続けて鳴る
	_mix("shoot_cutter", [
		[0.0, 0.07, 190.0, 150.0, 0.55, 0.45, 28.0, 0.75],
		[0.0, 0.05, 2600.0, 2100.0, 0.75, 0.8, 55.0, 0.45],
		[0.0, 0.006, 0.0, 0.0, 1.0, 0.9, 300.0, 0.3],
	])
	# 跳ね返り: 金属をはじく短く高い「きん」
	_mix("bounce", [
		[0.0, 0.16, 3600.0, 2900.0, 0.05, 0.5, 24.0, 0.55],
		[0.0, 0.12, 1800.0, 1450.0, 0.1, 0.5, 30.0, 0.35],
		[0.0, 0.008, 0.0, 0.0, 1.0, 0.9, 260.0, 0.45],
	])
	_mix("overheat", [
		[0.0, 0.9, 0.0, 0.0, 1.0, 0.55, 3.5, 0.55],
		[0.0, 0.35, 1100.0, 300.0, 0.15, 0.4, 6.0, 0.5],
	] + _click(0.0, 2600.0, 0.6))
	# 銃の動き
	_mix("pump", _scrape(0.0, 0.07, 0.35) + _click(0.07, 1600.0, 0.8) + _scrape(0.12, 0.06, 0.3) + _click(0.2, 2000.0, 0.9))
	_mix("bolt", _click(0.0, 2200.0, 0.6) + _scrape(0.05, 0.08, 0.35) + _click(0.13, 1700.0, 0.8) + _scrape(0.22, 0.07, 0.3) + _click(0.3, 1900.0, 0.8) + _click(0.38, 2400.0, 0.6))
	_mix("mag_out", _click(0.0, 2500.0, 0.6) + _scrape(0.02, 0.09, 0.3))
	_mix("mag_in", _scrape(0.0, 0.05, 0.25) + _click(0.05, 1800.0, 0.9) + _click(0.08, 2600.0, 0.4))
	_mix("mag_out_rifle", _click(0.0, 1900.0, 0.7) + _scrape(0.03, 0.12, 0.35))
	_mix("mag_in_rifle", _scrape(0.0, 0.07, 0.3) + _click(0.07, 1400.0, 1.0) + _click(0.1, 2200.0, 0.4))
	# 軽機関銃の箱の弾倉: ふたを開けて箱を外す、箱を付けてふたを閉める
	_mix("mag_out_lmg", _click(0.0, 1700.0, 0.8) + _scrape(0.05, 0.1, 0.3) + _click(0.18, 1300.0, 0.6))
	_mix("mag_in_lmg", _scrape(0.0, 0.08, 0.3) + _click(0.08, 1300.0, 1.0) + _click(0.2, 1900.0, 1.0))
	_mix("rack_pistol", _scrape(0.0, 0.04, 0.3) + _click(0.04, 2100.0, 1.0))
	_mix("rack_rifle", _scrape(0.0, 0.07, 0.35) + _click(0.07, 1500.0, 0.9) + _click(0.15, 1800.0, 1.0))
	_mix("shell_in", [[0.0, 0.06, 320.0, 200.0, 0.5, 0.3, 50.0, 0.7]] + _click(0.04, 1500.0, 0.6))
	# 素手
	_mix("punch", [
		[0.0, 0.08, 0.0, 0.0, 1.0, 0.2, 30.0, 0.35],
		[0.04, 0.12, 120.0, 60.0, 0.5, 0.12, 30.0, 1.0],
	])
	_mix("kick", [
		[0.0, 0.12, 0.0, 0.0, 1.0, 0.15, 20.0, 0.35],
		[0.06, 0.18, 90.0, 45.0, 0.5, 0.1, 22.0, 1.1],
	])


## 回転する刃のうなり (くり返して鳴らす音)。0.5 秒で1周する音だけを重ね、つなぎ目で途切れないようにする。
## モーターの低い音、刃の歯が空気を切る音 (60 回/秒の強弱)、高い金属のうなり。
func _make_spin_loop() -> void:
	var length: float = 0.5
	var count: int = int(length * RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / RATE
		var teeth: float = 0.6 + 0.4 * sin(TAU * 60.0 * t)
		var motor: float = 0.45 * sin(TAU * 120.0 * t) + 0.25 * sin(TAU * 240.0 * t + 0.7)
		var blade: float = (0.3 * sin(TAU * 480.0 * t) + 0.18 * sin(TAU * 960.0 * t + 1.3)) * teeth
		var whine: float = 0.1 * sin(TAU * 2400.0 * t) * (0.7 + 0.3 * sin(TAU * 4.0 * t))
		var value: float = (motor + blade + whine) * 0.75
		data.encode_s16(i * 2, int(tanh(value) * 30000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.save_to_wav(SOUND_DIR + "spin_loop.wav")
