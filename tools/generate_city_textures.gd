extends SceneTree
## 1人用のステージ (サイバーパンクの裏街) の仮のテクスチャを作る。色は docs/GDD.md のパレットから選ぶ。
## 実行: GODOT --headless --path . -s tools/generate_city_textures.gd

const BLACK: Color = Color("0a0a12")
const DARK: Color = Color("16141c")
const METAL: Color = Color("2a2734")
const METAL_LIGHT: Color = Color("45414f")
const WALL: Color = Color("2b2440")
const WALL_LIGHT: Color = Color("544a78")
const NAVY_DARK: Color = Color("1c2848")
const NAVY: Color = Color("2e4270")
const NAVY_LIGHT: Color = Color("4a64a0")
const TEAL_DARK: Color = Color("123a38")
const TEAL: Color = Color("4fb8a8")
const TEAL_LIGHT: Color = Color("8fe0d0")
const CYAN: Color = Color("3fd0d8")
const MAGENTA: Color = Color("f05ad0")
const RED: Color = Color("e8433f")
const YELLOW: Color = Color("f2c14e")
const OUT: String = "res://assets/textures/"


func _initialize() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	_wall()
	_floor(random)
	_crate()
	_rack(random)
	_screen(random)
	quit()


func _fill(image: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	image.fill_rect(Rect2i(x, y, w, h), color)


## 壁: 縦長の金属の板を並べた壁。継ぎ目、上の縁の光、留め具。
func _wall() -> void:
	var image: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(WALL)
	for x: int in [0, 16]:
		_fill(image, x, 0, 1, 32, DARK)
		_fill(image, x + 1, 0, 1, 32, WALL_LIGHT)
	_fill(image, 0, 0, 32, 1, DARK)
	_fill(image, 0, 1, 32, 1, WALL_LIGHT)
	_fill(image, 0, 20, 32, 1, DARK)
	_fill(image, 0, 21, 32, 1, METAL_LIGHT)
	for x: int in [4, 12, 20, 28]:
		image.set_pixel(x, 4, METAL_LIGHT)
		image.set_pixel(x, 24, METAL_LIGHT)
	# 古い配管の跡
	_fill(image, 6, 8, 1, 10, DARK)
	_fill(image, 24, 26, 6, 1, DARK)
	image.save_png(OUT + "city_wall.png")


## 床: 黒っぽい鉄板の床。格子の溝と、ところどころのしみ。
func _floor(random: RandomNumberGenerator) -> void:
	var image: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(METAL)
	for i: int in [0, 16]:
		_fill(image, i, 0, 1, 32, DARK)
		_fill(image, 0, i, 32, 1, DARK)
	for y: int in range(3, 32, 4):
		for x: int in range(3, 32, 4):
			if x % 16 != 0 and y % 16 != 0:
				image.set_pixel(x, y, METAL_LIGHT)
	for i: int in 10:
		image.set_pixel(random.randi_range(1, 30), random.randi_range(1, 30), DARK)
	image.save_png(OUT + "city_floor.png")


## 置かれた物 (箱、棚、台): 波板の貨物コンテナ。上下の縁と縦の溝。
func _crate() -> void:
	var image: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(NAVY)
	for x: int in range(0, 32, 4):
		_fill(image, x, 0, 1, 32, NAVY_DARK)
		_fill(image, x + 1, 0, 1, 32, NAVY_LIGHT)
	_fill(image, 0, 0, 32, 2, METAL)
	_fill(image, 0, 30, 32, 2, METAL)
	_fill(image, 0, 2, 32, 1, METAL_LIGHT)
	# 警告の帯
	for x: int in range(0, 32, 4):
		_fill(image, x, 27, 2, 2, YELLOW)
		_fill(image, x + 2, 27, 2, 2, BLACK)
	image.save_png(OUT + "city_crate.png")


## サーバーの棚: 黒い枠に、機械が段に並び、小さな光が点る (自分で光る)。
func _rack(random: RandomNumberGenerator) -> void:
	var image: Image = Image.create_empty(16, 32, false, Image.FORMAT_RGBA8)
	image.fill(BLACK)
	for y: int in range(1, 31, 4):
		_fill(image, 1, y, 14, 3, METAL)
		_fill(image, 1, y, 14, 1, METAL_LIGHT)
		var lights: Array[Color] = [CYAN, TEAL, TEAL_LIGHT, MAGENTA]
		for i: int in 3:
			image.set_pixel(random.randi_range(2, 6), y + 1, lights[random.randi_range(0, lights.size() - 1)])
		_fill(image, 9, y + 1, 5, 1, DARK)
	image.save_png(OUT + "city_rack.png")


## 大きな画面 (自分で光る): 走査線と、流れる文字のような点。
func _screen(random: RandomNumberGenerator) -> void:
	var image: Image = Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(TEAL_DARK)
	for y: int in range(0, 32, 2):
		_fill(image, 0, y, 32, 1, BLACK)
	for y: int in range(1, 32, 2):
		var x: int = random.randi_range(0, 8)
		while x < 30:
			var length: int = random.randi_range(1, 5)
			_fill(image, x, y, mini(length, 32 - x), 1, TEAL if random.randf() < 0.7 else CYAN)
			x += length + random.randi_range(1, 6)
	_fill(image, 2, 3, 3, 1, RED)
	image.save_png(OUT + "city_screen.png")
