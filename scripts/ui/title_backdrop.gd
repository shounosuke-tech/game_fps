class_name TitleBackdrop
extends Control
## タイトル画面の背景。夜の裏街を 320x180 のドットで描き、動かす。
## 遠くのビル (ゆっくり流れる、窓がときどき点く)、路地の両側の壁と、ちらつくネオンの看板、流れる広告の画面、雨、水たまりに映るネオン。
## 色は GDD のパレット (基本、紺の服、光る部品) から選ぶ。

const W: int = 320
const H: int = 180
## 地面 (水たまり) の上端の高さ
const GROUND_Y: int = 150
const SKY_TOP: Color = Color("0e1428")
const SKY_BOTTOM: Color = Color("0a0a12")
const FAR_BUILDING: Color = Color("16141c")
const MID_BUILDING: Color = Color("1c2848")
const MID_EDGE: Color = Color("2e4270")
const WALL: Color = Color("0a0a12")
const WALL_LINE: Color = Color("2b2440")
const RAIN: Color = Color("4a64a0")
const WINDOW_COLORS: Array[Color] = [Color("f2c14e"), Color("3fd0d8"), Color("f08070")]
## 光る部品の2色 (暗い方、明るい方)
const NEON_PINK: Array[Color] = [Color("f05ad0"), Color("f8a8e8")]
const NEON_CYAN: Array[Color] = [Color("3fd0d8"), Color("b0f4f4")]
const NEON_YELLOW: Array[Color] = [Color("f2c14e"), Color("f8e08a")]
## 遠くと中ほどのビルが流れる速さ (ドット/秒)。近いほど速い
const FAR_SPEED: float = 2.0
const MID_SPEED: float = 5.0
## ビルの並びの長さ (ドット)。この長さで繰り返す
const LOOP: int = 640
const RAIN_DROPS: int = 70
const RAIN_SPEED: float = 230.0

## 背景が始まってからの時間 (秒)。描く物はすべてこの時間から決まる
var time: float = 0.0
## 文字を読みやすくするため、暗く塗りつぶす範囲 (大きさが 0 なら塗らない)。対戦の選択画面で使う
var cover: Rect2i = Rect2i():
	set(value):
		cover = value
		queue_redraw()
var _far: Array[Rect2i] = []
var _mid: Array[Rect2i] = []
var _windows: Array[Vector3i] = []
var _drops: Array[Vector2] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 2026
	_far = _skyline(random, 14, 30, 60, 125)
	_mid = _skyline(random, 26, 48, 40, 90)
	# 遠くのビルの窓: (ビルの番号, x, y)。点いているかは時間で変わる
	for index: int in _far.size():
		var building: Rect2i = _far[index]
		for y: int in range(building.position.y + 4, GROUND_Y - 6, 5):
			for x: int in range(2, building.size.x - 3, 4):
				if random.randf() < 0.22:
					_windows.append(Vector3i(index, x, y))
	for i: int in RAIN_DROPS:
		_drops.append(Vector2(random.randf_range(0.0, W + 40.0), random.randf_range(0.0, H)))


func _process(delta: float) -> void:
	advance(delta)


## 時間を進めて描き直す。
func advance(delta: float) -> void:
	time += delta
	queue_redraw()


## ビルの並び。幅と高さを決めた範囲で選び、LOOP の長さまで並べる。y は上端。
func _skyline(random: RandomNumberGenerator, min_width: int, max_width: int, min_height: int, max_height: int) -> Array[Rect2i]:
	var list: Array[Rect2i] = []
	var x: int = 0
	while x < LOOP:
		var width: int = random.randi_range(min_width, max_width)
		var height: int = random.randi_range(min_height, max_height)
		list.append(Rect2i(x, GROUND_Y - height, width, height))
		x += width + random.randi_range(0, 4)
	return list


## ネオンが点いているか。ふだんは点いていて、ときどき短く消える (seed ごとに違う間合い)。
static func neon_on(seed_value: int, at: float) -> bool:
	var slot: int = int(floorf(at * 8.0))
	var value: int = hash(seed_value * 7919 + slot) % 100
	return value >= 6


## 窓が点いているか。数秒ごとに、窓ごとに決まった割合で切り替わる。
static func window_on(seed_value: int, at: float) -> bool:
	var slot: int = int(floorf(at / 3.0 + float(seed_value % 7) / 7.0))
	return hash(seed_value * 31 + slot) % 100 < 80


func _draw() -> void:
	_draw_sky()
	_draw_far()
	_draw_mid()
	_draw_ground()
	_draw_walls()
	_draw_rain()
	if cover.has_area():
		draw_rect(Rect2(cover.position - Vector2i.ONE, cover.size + Vector2i(2, 2)), WALL_LINE)
		draw_rect(Rect2(cover.position, cover.size), WALL)


## 空: 上は紺、下は黒。間は1ドットおきの市松で混ぜる。
func _draw_sky() -> void:
	draw_rect(Rect2(0, 0, W, H), SKY_BOTTOM)
	draw_rect(Rect2(0, 0, W, 40), SKY_TOP)
	for y: int in range(40, 70):
		var every: int = 2 if y < 55 else 4
		for x: int in range(y % 2, W, every):
			draw_rect(Rect2(x, y, 1, 1), SKY_TOP)


func _draw_far() -> void:
	var shift: int = int(time * FAR_SPEED) % LOOP
	for index: int in _far.size():
		var building: Rect2i = _far[index]
		for copy: int in 2:
			var x: int = building.position.x - shift + copy * LOOP
			if x > W or x + building.size.x < 0:
				continue
			draw_rect(Rect2(x, building.position.y, building.size.x, building.size.y), FAR_BUILDING)
	for i: int in _windows.size():
		var window: Vector3i = _windows[i]
		if not window_on(i, time):
			continue
		var building: Rect2i = _far[window.x]
		for copy: int in 2:
			var x: int = building.position.x - shift + copy * LOOP + window.y
			if x >= 0 and x < W:
				draw_rect(Rect2(x, window.z, 2, 2), WINDOW_COLORS[i % WINDOW_COLORS.size()])


## 中ほどのビル。いくつかに、流れる広告の画面と縦のネオンを付ける。
func _draw_mid() -> void:
	var shift: int = int(time * MID_SPEED) % LOOP
	for index: int in _mid.size():
		var building: Rect2i = _mid[index]
		for copy: int in 2:
			var x: int = building.position.x - shift + copy * LOOP
			if x > W or x + building.size.x < 0:
				continue
			var top: int = building.position.y
			draw_rect(Rect2(x, top, building.size.x, building.size.y), MID_BUILDING)
			draw_rect(Rect2(x, top, 1, building.size.y), MID_EDGE)
			draw_rect(Rect2(x, top, building.size.x, 1), MID_EDGE)
			match index % 3:
				0:
					_draw_ad(Rect2i(x + 4, top + 8, building.size.x - 8, 14), index)
				1:
					var colors: Array[Color] = NEON_PINK if index % 2 == 0 else NEON_YELLOW
					_draw_vertical_sign(Vector2i(x + building.size.x - 7, top + 6), 4, colors, index)


## 流れる広告の画面: 斜めの縞が横へ流れ、ときどき色が入れ替わる。
func _draw_ad(rect: Rect2i, seed_value: int) -> void:
	draw_rect(Rect2(rect.position, rect.size), WALL)
	var swap: bool = int(floorf(time / 2.5 + seed_value)) % 2 == 0
	var a: Color = NEON_CYAN[0] if swap else NEON_PINK[0]
	var b: Color = NEON_PINK[1] if swap else NEON_CYAN[1]
	var offset: int = int(time * 12.0)
	for y: int in range(1, rect.size.y - 1):
		for x: int in range(1, rect.size.x - 1):
			var band: int = (x + y + offset) % 10
			if band < 2:
				draw_rect(Rect2(rect.position.x + x, rect.position.y + y, 1, 1), b)
			elif band < 4 and (x + y) % 2 == 0:
				draw_rect(Rect2(rect.position.x + x, rect.position.y + y, 1, 1), a)


## 縦のネオンの看板: 文字の代わりに、決まった形のブロックを縦に並べる。ときどき消える。
func _draw_vertical_sign(top: Vector2i, letters: int, colors: Array[Color], seed_value: int) -> void:
	var height: int = letters * 7 + 2
	draw_rect(Rect2(top.x - 1, top.y - 1, 7, height + 2), WALL)
	if not neon_on(seed_value, time):
		draw_rect(Rect2(top.x, top.y, 5, height), WALL_LINE)
		return
	draw_rect(Rect2(top.x, top.y, 5, height), colors[0])
	for i: int in letters:
		var shape: int = hash(seed_value * 13 + i)
		var y: int = top.y + 1 + i * 7
		draw_rect(Rect2(top.x + 1, y + 1, 3, 1), colors[1])
		draw_rect(Rect2(top.x + 1 + shape % 3, y + 2, 1, 3), colors[1])
		draw_rect(Rect2(top.x + 1, y + 4 + (shape >> 3) % 2, 3, 1), colors[1])


## 地面: 暗い路面に、ネオンの色が揺れながら映る。
func _draw_ground() -> void:
	draw_rect(Rect2(0, GROUND_Y, W, H - GROUND_Y), WALL)
	for y: int in range(GROUND_Y + 2, H, 3):
		var wobble: int = int(sin(time * 2.0 + y * 0.7) * 2.0)
		draw_rect(Rect2(30 + wobble, y, 10, 1), NEON_PINK[0])
		draw_rect(Rect2(282 - wobble, y, 9, 1), NEON_CYAN[0])
		if y % 2 == 0:
			draw_rect(Rect2(140 + wobble * 2, y, 40, 1), WALL_LINE)


## 手前の路地の壁 (左右)。左に縦の看板、右に矢印の形に光が流れる看板、上に横の看板と電線。
func _draw_walls() -> void:
	draw_rect(Rect2(0, 0, 46, H), WALL)
	draw_rect(Rect2(274, 0, 46, H), WALL)
	for y: int in range(6, H, 12):
		draw_rect(Rect2(0, y, 46, 1), WALL_LINE)
		draw_rect(Rect2(274, y, 46, 1), WALL_LINE)
	draw_rect(Rect2(45, 0, 1, H), WALL_LINE)
	draw_rect(Rect2(274, 0, 1, H), WALL_LINE)
	# 電線 (たるんだ線)
	for x: int in range(46, 274):
		var sag: float = sin(float(x - 46) / 228.0 * PI)
		draw_rect(Rect2(x, 18 + int(sag * 10.0), 1, 1), WALL_LINE)
		draw_rect(Rect2(x, 30 + int(sag * 6.0), 1, 1), WALL_LINE)
	_draw_vertical_sign(Vector2i(30, 40), 6, NEON_PINK, 1)
	_draw_vertical_sign(Vector2i(8, 70), 4, NEON_CYAN, 4)
	_draw_arrow_sign(Rect2i(280, 56, 34, 14))
	_draw_vertical_sign(Vector2i(300, 90), 5, NEON_YELLOW, 9)
	# 屋台の日よけ (左下と右下)
	for i: int in 4:
		var color: Color = NEON_PINK[0] if i % 2 == 0 else WALL_LINE
		draw_rect(Rect2(46 + i * 8, 128, 8, 4), color)
		draw_rect(Rect2(242 + i * 8, 132, 8, 4), NEON_CYAN[0] if i % 2 == 0 else WALL_LINE)
	draw_rect(Rect2(48, 132, 30, 18), WALL)
	draw_rect(Rect2(244, 136, 30, 14), WALL)
	draw_rect(Rect2(50, 134, 26, 1), NEON_YELLOW[0])


## 矢印の形に並んだ光が、順に流れる看板。
func _draw_arrow_sign(rect: Rect2i) -> void:
	draw_rect(Rect2(rect.position, rect.size), Color("16141c"))
	var step: int = int(time * 10.0)
	var middle: int = rect.position.y + rect.size.y / 2
	for i: int in 7:
		var x: int = rect.position.x + 3 + i * 4
		var lit: bool = (i + step) % 4 == 0
		var color: Color = NEON_CYAN[1] if lit else NEON_CYAN[0]
		var reach: int = clampi(3 - absi(i - 5), 0, 3) if i >= 4 else 0
		draw_rect(Rect2(x, middle - 1 - reach, 2, 2 + reach * 2), color)


func _draw_rain() -> void:
	for i: int in _drops.size():
		var start: Vector2 = _drops[i]
		var fall: float = fmod(start.y + time * RAIN_SPEED * (0.85 + float(i % 4) * 0.08), float(H))
		var x: int = int(fmod(start.x - fall * 0.25, float(W + 40))) - 20
		draw_rect(Rect2(x, int(fall), 1, 4), RAIN)
