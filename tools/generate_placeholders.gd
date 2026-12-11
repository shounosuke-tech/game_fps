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
	_flash()
	_target()
	_bullet_and_notice()
	_pickups()
	_skills()
	# 音: 長さ, 開始と終了の周波数, ノイズの割合, 減衰の速さ, 音量 [, 震えの速さ (Hz、0 でなし), 矩形波の幅 (0.5 で半分)]
	_sound("shoot", [[0.26, 320.0, 45.0, 0.6, 14.0, 0.9]])
	# 自分の側の音 (サイバーパンク): 当たりは電子の短い音、倒れる・クリアは機械が落ちる・立ち上がる音。
	_sound("hit", [[0.03, 1400.0, 1400.0, 0.0, 20.0, 0.5, 0.0, 0.25], [0.05, 2100.0, 1900.0, 0.0, 30.0, 0.45, 0.0, 0.25]])
	_sound("headshot", [[0.03, 2600.0, 2600.0, 0.1, 5.0, 0.55, 0.0, 0.2], [0.2, 3200.0, 3600.0, 0.0, 12.0, 0.5, 40.0, 0.2]])
	_sound("down", [[0.06, 1760.0, 1760.0, 0.0, 6.0, 0.5, 0.0, 0.25], [0.06, 1320.0, 1320.0, 0.0, 6.0, 0.5, 0.0, 0.25], [0.2, 880.0, 220.0, 0.15, 10.0, 0.55, 25.0, 0.25]])
	_sound("wall", [[0.03, 2400.0, 2200.0, 0.5, 60.0, 0.4], [0.08, 180.0, 80.0, 0.8, 40.0, 0.45]])
	_sound("empty", [[0.02, 2600.0, 2600.0, 0.2, 90.0, 0.45, 0.0, 0.15], [0.03, 1.0, 1.0, 0.0, 0.0, 0.0], [0.02, 2000.0, 2000.0, 0.2, 90.0, 0.4, 0.0, 0.15]])
	_sound("reload_start", [[0.05, 500.0, 250.0, 0.4, 50.0, 0.5]])
	_sound("reload_end", [[0.05, 300.0, 300.0, 0.3, 50.0, 0.5], [0.07, 600.0, 600.0, 0.2, 45.0, 0.6]])
	# 敵の音 (サイバーパンク): 気付くと電子音2つ、警備兵は充電してから光線、チンピラは機械の腕のうなりと金属音。
	_sound("notice", [[0.05, 1200.0, 1200.0, 0.0, 4.0, 0.45, 0.0, 0.25], [0.03, 1.0, 1.0, 0.0, 0.0, 0.0], [0.09, 1600.0, 1700.0, 0.0, 8.0, 0.45, 0.0, 0.25]])
	_sound("enemy_windup", [[0.38, 300.0, 1800.0, 0.05, 0.3, 0.42, 30.0, 0.25]])
	_sound("enemy_shoot", [[0.14, 1800.0, 200.0, 0.15, 16.0, 0.6, 0.0, 0.25]])
	_sound("melee_windup", [[0.1, 150.0, 150.0, 0.6, 3.0, 0.5], [0.3, 220.0, 700.0, 0.25, 0.5, 0.55, 45.0, 0.3]])
	_sound("melee_swing", [[0.16, 600.0, 100.0, 0.8, 10.0, 0.75], [0.08, 2300.0, 2100.0, 0.3, 40.0, 0.55, 0.0, 0.2]])
	_sound("player_hurt", [[0.22, 160.0, 70.0, 0.4, 8.0, 0.8, 55.0, 0.3]])
	_sound("death", [[0.12, 660.0, 640.0, 0.0, 3.0, 0.55, 0.0, 0.25], [0.12, 440.0, 420.0, 0.0, 3.0, 0.55, 0.0, 0.25], [0.6, 330.0, 40.0, 0.2, 4.0, 0.6, 18.0, 0.25]])
	_sound("clear", [[0.08, 523.0, 523.0, 0.0, 5.0, 0.45, 0.0, 0.25], [0.08, 784.0, 784.0, 0.0, 5.0, 0.45, 0.0, 0.25], [0.08, 1047.0, 1047.0, 0.0, 5.0, 0.45, 0.0, 0.25], [0.08, 1568.0, 1568.0, 0.0, 5.0, 0.45, 0.0, 0.25], [0.45, 2093.0, 2093.0, 0.0, 5.0, 0.45, 12.0, 0.25]])
	_sound("exit_open", [[0.18, 400.0, 400.0, 0.85, 8.0, 0.45], [0.08, 988.0, 988.0, 0.0, 6.0, 0.45, 0.0, 0.25], [0.2, 1319.0, 1319.0, 0.0, 8.0, 0.45, 0.0, 0.25]])
	_sound("pickup_health", [[0.08, 300.0, 300.0, 0.9, 20.0, 0.45], [0.18, 660.0, 1760.0, 0.0, 6.0, 0.45, 30.0, 0.25]])
	_sound("pickup_ammo", [[0.03, 900.0, 600.0, 0.6, 60.0, 0.55], [0.04, 1.0, 1.0, 0.0, 0.0, 0.0], [0.04, 1200.0, 1200.0, 0.4, 50.0, 0.5, 0.0, 0.2]])
	_sound("skill_get", [[0.3, 200.0, 1600.0, 0.05, 1.0, 0.4, 35.0, 0.25], [0.08, 1568.0, 1568.0, 0.0, 4.0, 0.45, 0.0, 0.25], [0.08, 2093.0, 2093.0, 0.0, 4.0, 0.45, 0.0, 0.25], [0.4, 3136.0, 3136.0, 0.0, 5.0, 0.4, 20.0, 0.25]])
	quit()


func _rect(image: Image, x: int, y: int, w: int, h: int, fill: Color, outline: Color = DARK) -> void:
	image.fill_rect(Rect2i(x, y, w, h), outline)
	image.fill_rect(Rect2i(x + 1, y + 1, w - 2, h - 2), fill)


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
			var duty: float = note[7] if note.size() > 7 else 0.5
			var square: float = 1.0 if fmod(phase, 1.0) < duty else -1.0
			var fade: float = exp(-progress * note[0] * note[4]) * minf(1.0, (count - i) / 60.0)
			# 震え: 音量を細かく上下させ、機械のうなりにする。
			var wobble: float = 1.0
			if note.size() > 6 and note[6] > 0.0:
				wobble = 0.6 + 0.4 * sin(TAU * note[6] * i / RATE)
			var value: float = lerpf(square, noise, note[3]) * fade * note[5] * wobble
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


## 回復の注射器 (青緑の薬が入った、押し当てて使う物) と、弾の箱 (黄)。
func _pickups() -> void:
	var bottle: Image = Image.create_empty(16, 24, false, Image.FORMAT_RGBA8)
	bottle.fill_rect(Rect2i(7, 0, 2, 3), CREAM)
	_rect(bottle, 4, 2, 8, 4, MID)
	_rect(bottle, 3, 5, 10, 13, TEAL)
	bottle.fill_rect(Rect2i(5, 7, 1, 9), CREAM)
	for y: int in [8, 11, 14]:
		bottle.fill_rect(Rect2i(8, y, 3, 1), DARK)
	_rect(bottle, 5, 17, 6, 3, MID)
	_rect(bottle, 2, 19, 12, 5, SHADE)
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


