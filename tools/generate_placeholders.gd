extends SceneTree
## 仮素材（ドット絵と効果音）を作る。本番の素材に差し替えたら不要になる。
## 実行: GODOT --headless --path . -s tools/generate_placeholders.gd

const RATE: int = 22050
const DARK: Color = Color("0a0a12")
const SHADE: Color = Color("2b2440")
const MID: Color = Color("544a78")
const CREAM: Color = Color("f4f0e0")
const RED: Color = Color("e8433f")
const YELLOW: Color = Color("f2c14e")
const TEAL: Color = Color("4fb8a8")


func _initialize() -> void:
	_gun()
	_flash()
	_target()
	_enemy()
	_melee()
	_bullet_and_notice()
	_pickups()
	_skills()
	_versus_body()
	_versus_guns()
	# 音: 長さ, 開始と終了の周波数, ノイズの割合, 減衰の速さ, 音量
	_sound("shoot", [[0.26, 320.0, 45.0, 0.6, 14.0, 0.9]])
	_sound("hit", [[0.04, 900.0, 900.0, 0.0, 20.0, 0.6], [0.07, 1350.0, 1350.0, 0.0, 30.0, 0.6]])
	_sound("headshot", [[0.03, 2100.0, 2100.0, 0.0, 5.0, 0.6], [0.22, 2800.0, 2800.0, 0.0, 14.0, 0.6]])
	_sound("down", [[0.07, 660.0, 660.0, 0.0, 8.0, 0.6], [0.07, 880.0, 880.0, 0.0, 8.0, 0.6], [0.16, 1320.0, 1320.0, 0.0, 16.0, 0.6]])
	_sound("wall", [[0.09, 160.0, 70.0, 0.7, 40.0, 0.5]])
	_sound("empty", [[0.03, 1800.0, 1400.0, 0.3, 90.0, 0.5]])
	_sound("reload_start", [[0.05, 500.0, 250.0, 0.4, 50.0, 0.5]])
	_sound("reload_end", [[0.05, 300.0, 300.0, 0.3, 50.0, 0.5], [0.07, 600.0, 600.0, 0.2, 45.0, 0.6]])
	_sound("notice", [[0.06, 520.0, 520.0, 0.0, 6.0, 0.5], [0.12, 1040.0, 1040.0, 0.0, 12.0, 0.5]])
	_sound("enemy_windup", [[0.4, 110.0, 440.0, 0.1, 0.5, 0.5]])
	_sound("enemy_shoot", [[0.18, 700.0, 120.0, 0.2, 14.0, 0.6]])
	_sound("melee_windup", [[0.12, 180.0, 180.0, 0.3, 2.0, 0.6], [0.3, 140.0, 520.0, 0.3, 1.0, 0.6]])
	_sound("melee_swing", [[0.2, 900.0, 200.0, 0.85, 12.0, 0.8]])
	_sound("player_hurt", [[0.22, 190.0, 60.0, 0.35, 9.0, 0.8]])
	_sound("death", [[0.14, 330.0, 320.0, 0.0, 4.0, 0.6], [0.14, 262.0, 250.0, 0.0, 4.0, 0.6], [0.4, 196.0, 90.0, 0.05, 5.0, 0.6]])
	_sound("clear", [[0.1, 523.0, 523.0, 0.0, 5.0, 0.5], [0.1, 659.0, 659.0, 0.0, 5.0, 0.5], [0.1, 784.0, 784.0, 0.0, 5.0, 0.5], [0.4, 1047.0, 1047.0, 0.0, 6.0, 0.5]])
	_sound("exit_open", [[0.12, 392.0, 392.0, 0.0, 4.0, 0.5], [0.3, 587.0, 587.0, 0.0, 6.0, 0.5]])
	_sound("pickup_health", [[0.06, 660.0, 660.0, 0.0, 6.0, 0.5], [0.06, 880.0, 880.0, 0.0, 6.0, 0.5], [0.14, 1320.0, 1500.0, 0.0, 10.0, 0.5]])
	_sound("pickup_ammo", [[0.04, 400.0, 300.0, 0.5, 40.0, 0.6], [0.05, 800.0, 800.0, 0.2, 40.0, 0.5]])
	_sound("skill_get", [[0.08, 523.0, 523.0, 0.0, 4.0, 0.5], [0.08, 784.0, 784.0, 0.0, 4.0, 0.5], [0.08, 1047.0, 1047.0, 0.0, 4.0, 0.5], [0.5, 1568.0, 1568.0, 0.0, 5.0, 0.5]])
	# 対戦の銃 (W-1 の仮の音)
	_sound("shoot_handgun", [[0.2, 420.0, 60.0, 0.65, 16.0, 0.9]])
	_sound("shoot_smg", [[0.09, 600.0, 120.0, 0.7, 30.0, 0.8]])
	_sound("shoot_rifle", [[0.16, 300.0, 50.0, 0.75, 18.0, 0.95]])
	_sound("shoot_shotgun", [[0.36, 220.0, 30.0, 0.9, 9.0, 1.0]])
	_sound("shoot_sniper", [[0.5, 260.0, 25.0, 0.8, 6.0, 1.0]])
	_sound("pump", [[0.06, 300.0, 200.0, 0.6, 40.0, 0.6], [0.08, 450.0, 380.0, 0.5, 35.0, 0.6]])
	_sound("bolt", [[0.05, 700.0, 600.0, 0.4, 50.0, 0.5], [0.05, 500.0, 420.0, 0.4, 50.0, 0.5], [0.07, 900.0, 900.0, 0.3, 45.0, 0.6]])
	_sound("punch", [[0.12, 700.0, 150.0, 0.85, 20.0, 0.7]])
	_sound("kick", [[0.18, 500.0, 90.0, 0.85, 14.0, 0.85]])
	quit()


## 対戦の銃 (後ろから見た手元の絵と、床に置かれた横向きの絵) と、素手。W-1 の仮の絵。
func _versus_guns() -> void:
	# 手元の絵: 64x60。下の真ん中を両手で握る。
	var shapes: Dictionary = {
		"handgun": [[27, 8, 10, 18, MID], [24, 22, 16, 14, SHADE]],
		"smg": [[26, 4, 12, 22, MID], [28, 0, 8, 6, SHADE], [22, 22, 20, 12, SHADE], [29, 30, 6, 14, MID]],
		"rifle": [[28, 0, 8, 10, SHADE], [24, 8, 16, 20, MID], [21, 24, 22, 12, SHADE], [32, 28, 8, 16, YELLOW]],
		"shotgun": [[26, 0, 12, 8, SHADE], [24, 6, 16, 10, YELLOW], [22, 16, 20, 12, MID], [20, 26, 24, 10, YELLOW]],
		"sniper": [[29, 0, 6, 10, SHADE], [22, 6, 20, 8, DARK], [25, 12, 14, 14, MID], [20, 24, 24, 12, YELLOW]],
	}
	for name: String in shapes:
		var g: Image = Image.create_empty(64, 60, false, Image.FORMAT_RGBA8)
		for part: Array in shapes[name]:
			_rect(g, part[0], part[1], part[2], part[3], part[4])
		_rect(g, 26, 34, 12, 26, SHADE)
		for side: int in 2:
			for finger: int in 4:
				var x: int = 14 + finger if side == 0 else 34 - finger
				_rect(g, x, 33 + finger * 5, 16, 7, CREAM)
			_rect(g, 8 if side == 0 else 40, 48, 16, 12, CREAM)
		g.save_png("res://assets/sprites/placeholder_view_%s.png" % name)
	# 素手: 左右の拳。
	var fists: Image = Image.create_empty(64, 60, false, Image.FORMAT_RGBA8)
	for side: int in 2:
		var x: int = 4 if side == 0 else 40
		_rect(fists, x, 30, 20, 18, CREAM)
		for knuckle: int in 4:
			fists.fill_rect(Rect2i(x + 2 + knuckle * 4, 32, 3, 3), MID)
		_rect(fists, x + 4, 46, 12, 14, CREAM)
	fists.save_png("res://assets/sprites/placeholder_view_fists.png")
	# 床に置かれた絵: 40x16。横向き。
	var sides: Dictionary = {
		"handgun": [[12, 4, 14, 5, MID], [12, 8, 5, 7, SHADE]],
		"smg": [[6, 4, 24, 6, MID], [14, 9, 4, 7, SHADE], [24, 9, 4, 5, SHADE], [2, 5, 5, 4, SHADE]],
		"rifle": [[2, 5, 36, 5, MID], [18, 9, 5, 7, SHADE], [26, 9, 4, 5, SHADE], [0, 4, 8, 7, YELLOW]],
		"shotgun": [[2, 5, 36, 4, SHADE], [20, 8, 12, 4, YELLOW], [0, 5, 8, 7, YELLOW]],
		"sniper": [[0, 7, 40, 4, MID], [14, 2, 14, 4, DARK], [0, 6, 10, 7, YELLOW], [20, 10, 4, 5, SHADE]],
	}
	for name: String in sides:
		var w: Image = Image.create_empty(40, 16, false, Image.FORMAT_RGBA8)
		for part: Array in sides[name]:
			_rect(w, part[0], part[1], part[2], part[3], part[4])
		w.save_png("res://assets/sprites/placeholder_world_%s.png" % name)


func _rect(image: Image, x: int, y: int, w: int, h: int, fill: Color, outline: Color = DARK) -> void:
	image.fill_rect(Rect2i(x, y, w, h), outline)
	image.fill_rect(Rect2i(x + 1, y + 1, w - 2, h - 2), fill)


## 後ろから見た射的銃と、それを握る両手。
func _gun() -> void:
	var g: Image = Image.create_empty(64, 60, false, Image.FORMAT_RGBA8)
	_rect(g, 27, 2, 10, 12, MID)
	_rect(g, 30, 0, 4, 5, RED)
	_rect(g, 24, 10, 16, 16, MID)
	g.fill_rect(Rect2i(25, 11, 3, 14), CREAM)
	g.fill_rect(Rect2i(36, 11, 3, 14), SHADE)
	_rect(g, 22, 22, 20, 14, YELLOW)
	g.fill_rect(Rect2i(23, 33, 18, 2), RED)
	_rect(g, 24, 18, 5, 6, SHADE)
	_rect(g, 35, 18, 5, 6, SHADE)
	_rect(g, 26, 34, 12, 26, SHADE)
	for side: int in 2:
		for finger: int in 4:
			var x: int = 14 + finger if side == 0 else 34 - finger
			_rect(g, x, 33 + finger * 5, 16, 7, CREAM)
		_rect(g, 8 if side == 0 else 40, 48, 16, 12, CREAM)
	g.save_png("res://assets/sprites/placeholder_gun.png")


func _flash() -> void:
	var f: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y: int in 32:
		for x: int in 32:
			var p: Vector2 = Vector2(x - 15.5, y - 15.5)
			var reach: float = 9.0 + 6.0 * cos(p.angle() * 8.0)
			if p.length() < reach:
				f.set_pixel(x, y, CREAM if p.length() < reach * 0.6 else YELLOW)
	f.save_png("res://assets/sprites/placeholder_flash.png")


## 左: 通常、右: 被弾。顔の付いた射的の的。
func _target() -> void:
	var t: Image = Image.create_empty(64, 40, false, Image.FORMAT_RGBA8)
	for frame: int in 2:
		var ox: int = frame * 32
		_rect(t, ox + 14, 28, 4, 12, MID)
		_rect(t, ox + 9, 37, 14, 3, MID)
		for y: int in 32:
			for x: int in 32:
				var d: float = Vector2(x - 15.5, y - 15.5).length()
				if d < 15.5:
					var ring: Color = CREAM
					if d >= 14.5:
						ring = DARK
					elif d >= 11.0:
						ring = RED if frame == 0 else YELLOW
					t.set_pixel(ox + x, y, ring)
		if frame == 0:
			t.fill_rect(Rect2i(ox + 10, 11, 3, 5), DARK)
			t.fill_rect(Rect2i(ox + 19, 11, 3, 5), DARK)
			t.fill_rect(Rect2i(ox + 12, 20, 8, 2), DARK)
			t.fill_rect(Rect2i(ox + 11, 19, 1, 2), DARK)
			t.fill_rect(Rect2i(ox + 20, 19, 1, 2), DARK)
		else:
			for i: int in 5:
				for left: int in [9, 18]:
					t.set_pixel(ox + left + i, 10 + i, DARK)
					t.set_pixel(ox + left + i, 14 - i, DARK)
			_rect(t, ox + 13, 18, 6, 7, RED)
	t.save_png("res://assets/sprites/placeholder_target.png")


func _sound(file: String, notes: Array) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	var data: PackedByteArray = PackedByteArray()
	for note: Array in notes:
		var count: int = int(note[0] * RATE)
		var phase: float = 0.0
		var noise: float = 0.0
		for i: int in count:
			var progress: float = float(i) / count
			phase += lerpf(note[1], note[2], sqrt(progress)) / RATE
			if i % 3 == 0:
				noise = random.randf_range(-1.0, 1.0)
			var square: float = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			var fade: float = exp(-progress * note[0] * note[4]) * minf(1.0, (count - i) / 60.0)
			var value: float = lerpf(square, noise, note[3]) * fade * note[5]
			data.resize(data.size() + 2)
			data.encode_s16(data.size() - 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.save_to_wav("res://assets/sounds/placeholder_%s.wav" % file)


func _disc(image: Image, cx: float, cy: float, rx: float, ry: float, fill: Color) -> void:
	for y: int in range(int(cy - ry) - 1, int(cy + ry) + 2):
		for x: int in range(int(cx - rx) - 1, int(cx + rx) + 2):
			var outer: float = Vector2((x - cx) / rx, (y - cy) / ry).length()
			var inner: float = Vector2((x - cx) / (rx - 1.2), (y - cy) / (ry - 1.2)).length()
			if outer <= 1.0:
				image.set_pixel(x, y, fill if inner <= 1.0 else DARK)


## 古びた熊の着ぐるみ。左から、歩き2枚、予備動作、被弾、倒れた姿。
func _enemy() -> void:
	var sheet: Image = Image.create_empty(48 * 5, 64, false, Image.FORMAT_RGBA8)
	for frame: int in 5:
		var e: Image = Image.create_empty(48, 64, false, Image.FORMAT_RGBA8)
		var fur: Color = YELLOW if frame == 3 else CREAM
		if frame == 4:
			_disc(e, 24, 57, 20, 6, fur)
			_disc(e, 13, 52, 10, 8, fur)
			for i: int in 4:
				e.set_pixel(10 + i, 50 + i, DARK)
				e.set_pixel(13 - i, 50 + i, DARK)
			sheet.blit_rect(e, Rect2i(0, 0, 48, 64), Vector2i(frame * 48, 0))
			continue
		var lift: int = [0, 3, 0, 0][frame]
		_disc(e, 18, 57 - lift, 6, 6, fur)
		_disc(e, 30, 54 + lift, 6, 6, fur)
		_disc(e, 10, 18 if frame == 2 else 38, 5, 9, fur)
		_disc(e, 38, 18 if frame == 2 else 38, 5, 9, fur)
		_disc(e, 24, 42, 13, 14, fur)
		_disc(e, 24, 44, 7, 8, MID)
		_disc(e, 13, 7, 6, 6, fur)
		_disc(e, 35, 7, 6, 6, fur)
		_disc(e, 24, 17, 15, 13, fur)
		# 片方の目はボタン、もう片方は取れた跡。
		var eye: Color = RED if frame == 2 else DARK
		e.fill_rect(Rect2i(16, 13, 4, 5), eye)
		for i: int in 4:
			e.set_pixel(28 + i, 13 + i, eye)
			e.set_pixel(31 - i, 13 + i, eye)
		_disc(e, 24, 20, 3, 2.5, SHADE)
		if frame == 2:
			_disc(e, 24, 26, 5, 3.5, RED)
		else:
			e.fill_rect(Rect2i(19, 25, 11, 1), DARK)
			for x: int in [20, 23, 26, 29]:
				e.fill_rect(Rect2i(x, 24, 1, 3), DARK)
		e.fill_rect(Rect2i(19, 31, 4, 4), RED)
		e.fill_rect(Rect2i(26, 31, 4, 4), RED)
		e.fill_rect(Rect2i(23, 32, 3, 2), DARK)
		sheet.blit_rect(e, Rect2i(0, 0, 48, 64), Vector2i(frame * 48, 0))
	sheet.save_png("res://assets/sprites/placeholder_enemy.png")



## 耳の長いウサギの着ぐるみ。左から、歩き2枚、予備動作 (腕を振り上げる)、被弾、倒れた姿、殴った瞬間。
func _melee() -> void:
	var sheet: Image = Image.create_empty(48 * 6, 64, false, Image.FORMAT_RGBA8)
	for frame: int in 6:
		var e: Image = Image.create_empty(48, 64, false, Image.FORMAT_RGBA8)
		var fur: Color = YELLOW if frame == 3 else CREAM
		if frame == 4:
			_disc(e, 26, 57, 19, 6, fur)
			_disc(e, 4, 55, 4, 3, fur)
			_disc(e, 12, 53, 9, 8, fur)
			for i: int in 4:
				e.set_pixel(9 + i, 50 + i, DARK)
				e.set_pixel(12 - i, 50 + i, DARK)
			sheet.blit_rect(e, Rect2i(0, 0, 48, 64), Vector2i(frame * 48, 0))
			continue
		var angry: bool = frame == 2 or frame == 5
		var lift: int = [0, 3, 0, 0, 0, 0][frame]
		_disc(e, 18, 58 - lift, 6, 4.5, fur)
		_disc(e, 30, 55 + lift, 6, 4.5, fur)
		_disc(e, 24, 43, 11, 13, fur)
		_disc(e, 24, 45, 6, 8, MID)
		# 腕: 普段は垂らし、予備動作で頭の上へ上げ、殴った瞬間は前へ振り下ろす。
		if frame == 2:
			_disc(e, 10, 15, 4, 11, fur)
			_disc(e, 38, 15, 4, 11, fur)
		elif frame == 5:
			_disc(e, 9, 49, 7, 6, fur)
			_disc(e, 39, 49, 7, 6, fur)
		else:
			_disc(e, 12, 42, 4, 11, fur)
			_disc(e, 36, 42, 4, 11, fur)
		# 片耳は折れている。
		_disc(e, 18, 8, 4, 8, fur)
		e.fill_rect(Rect2i(17, 3, 2, 9), MID)
		_disc(e, 34, 9, 8, 3.5, fur)
		_disc(e, 24, 20, 12, 10, fur)
		var eye: Color = RED if angry else DARK
		for x: int in [16, 28]:
			for i: int in 4:
				e.set_pixel(x + i, 15 + i, eye)
				e.set_pixel(x + 3 - i, 15 + i, eye)
		if angry:
			_disc(e, 24, 25, 4, 3, RED)
		else:
			for i: int in 8:
				e.set_pixel(20 + i, 25 + i % 2, DARK)
		# 首の赤い蝶ネクタイ。
		for i: int in 4:
			e.fill_rect(Rect2i(19 + i, 30 + i / 2, 1, 4 - i), RED)
			e.fill_rect(Rect2i(28 - i, 30 + i / 2, 1, 4 - i), RED)
		e.fill_rect(Rect2i(23, 31, 2, 2), DARK)
		sheet.blit_rect(e, Rect2i(0, 0, 48, 64), Vector2i(frame * 48, 0))
	sheet.save_png("res://assets/sprites/placeholder_melee.png")



## 回復のラムネ瓶 (青緑) と、射的のコルク弾の箱 (黄)。
func _pickups() -> void:
	var bottle: Image = Image.create_empty(16, 24, false, Image.FORMAT_RGBA8)
	_rect(bottle, 6, 0, 4, 3, CREAM)
	_rect(bottle, 5, 2, 6, 6, TEAL)
	_rect(bottle, 3, 7, 10, 17, TEAL)
	_disc(bottle, 8, 6, 2, 2, CREAM)
	bottle.fill_rect(Rect2i(5, 10, 1, 10), CREAM)
	bottle.fill_rect(Rect2i(4, 13, 8, 3), CREAM)
	bottle.fill_rect(Rect2i(5, 14, 6, 1), TEAL)
	bottle.save_png("res://assets/sprites/placeholder_health.png")
	var box: Image = Image.create_empty(24, 16, false, Image.FORMAT_RGBA8)
	_rect(box, 0, 3, 24, 13, YELLOW)
	_rect(box, 0, 3, 24, 4, YELLOW)
	for x: int in [4, 9, 14, 19]:
		_rect(box, x - 1, 0, 3, 5, CREAM)
	box.fill_rect(Rect2i(3, 9, 18, 3), RED)
	box.save_png("res://assets/sprites/placeholder_ammo.png")


func _bullet_and_notice() -> void:
	var b: Image = Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
	_disc(b, 6.5, 6.5, 6.5, 6.5, RED)
	b.fill_rect(Rect2i(5, 5, 4, 4), CREAM)
	b.save_png("res://assets/sprites/placeholder_bullet.png")
	var n: Image = Image.create_empty(8, 16, false, Image.FORMAT_RGBA8)
	_rect(n, 1, 0, 6, 10, RED)
	_rect(n, 1, 11, 6, 5, RED)
	n.save_png("res://assets/sprites/placeholder_notice.png")


## スキルの台に浮かぶ印。壁ジャンプ、弱点ダメージ増加、倒すと回復。
func _skills() -> void:
	var target: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	_disc(target, 7.5, 7.5, 7.5, 7.5, RED)
	_disc(target, 7.5, 7.5, 4.8, 4.8, CREAM)
	_disc(target, 7.5, 7.5, 2.4, 2.4, RED)
	target.save_png("res://assets/sprites/placeholder_skill_weak_point.png")
	var heart: Image = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y: int in 16:
		for x: int in 16:
			var p: Vector2 = Vector2((x - 7.5) / 7.0, (7.0 - y) / 7.0)
			# ハートの形の式。内側を塗り、縁を黒くする。
			var a: float = p.x * p.x + p.y * p.y - 0.55
			var value: float = a * a * a - p.x * p.x * p.y * p.y * p.y * 1.1
			if value <= 0.0:
				heart.set_pixel(x, y, TEAL)
	for y: int in 16:
		for x: int in 16:
			if heart.get_pixel(x, y).a == 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x < 0 or q.y < 0 or q.x > 15 or q.y > 15 or heart.get_pixel(q.x, q.y).a == 0.0:
					heart.set_pixel(x, y, DARK)
					break
	heart.fill_rect(Rect2i(4, 4, 2, 2), CREAM)
	heart.save_png("res://assets/sprites/placeholder_skill_kill_heal.png")


## 対戦の相手。作業服を着たマネキン人形が、射的銃を構える。左から、立ち姿、倒れた姿。
func _versus_body() -> void:
	var sheet: Image = Image.create_empty(32 * 2, 48, false, Image.FORMAT_RGBA8)
	var e: Image = Image.create_empty(32, 48, false, Image.FORMAT_RGBA8)
	# 脚と靴
	_rect(e, 10, 32, 5, 14, MID)
	_rect(e, 17, 32, 5, 14, MID)
	_rect(e, 9, 44, 6, 4, SHADE)
	_rect(e, 17, 44, 6, 4, SHADE)
	# 作業服の胴と、胸の名札
	_rect(e, 8, 15, 16, 19, MID)
	e.fill_rect(Rect2i(10, 18, 4, 2), CREAM)
	# 腕と、両手で構えた射的銃
	_rect(e, 5, 16, 4, 12, MID)
	_rect(e, 23, 16, 4, 12, MID)
	_rect(e, 10, 23, 13, 4, YELLOW)
	_rect(e, 20, 21, 10, 3, YELLOW)
	_disc(e, 7, 28, 2, 2, CREAM)
	_disc(e, 25, 28, 2, 2, CREAM)
	# 継ぎ目のある、のっぺりした頭
	_disc(e, 16, 8, 6.5, 7.5, CREAM)
	e.fill_rect(Rect2i(13, 7, 2, 2), DARK)
	e.fill_rect(Rect2i(18, 7, 2, 2), DARK)
	e.fill_rect(Rect2i(10, 13, 13, 1), MID)
	sheet.blit_rect(e, Rect2i(0, 0, 32, 48), Vector2i.ZERO)
	var d: Image = Image.create_empty(32, 48, false, Image.FORMAT_RGBA8)
	_rect(d, 6, 40, 20, 6, MID)
	_rect(d, 2, 44, 10, 4, MID)
	_disc(d, 27, 42, 4.5, 4, CREAM)
	_rect(d, 12, 37, 10, 3, YELLOW)
	sheet.blit_rect(d, Rect2i(0, 0, 32, 48), Vector2i(32, 0))
	sheet.save_png("res://assets/sprites/placeholder_versus_body.png")
