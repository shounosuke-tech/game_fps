extends SceneTree
## 題名のロゴ (LOW-RES RIOT) のドット絵を作る。文字の形はこのスクリプトの中で決めた 5x7 の点で描く (外部のフォントは使わない)。
## 色は docs/GDD.md のパレットから選ぶ。
## 実行: GODOT --headless --path . -s tools/generate_logo.gd

const OUT: String = "res://assets/sprites/logo.png"
const DARK: Color = Color("0a0a12")
const CREAM: Color = Color("f4f0e0")
const PINK_LIGHT: Color = Color("f8a8e8")
const MAGENTA: Color = Color("f05ad0")
const CYAN: Color = Color("3fd0d8")
const YELLOW_LIGHT: Color = Color("f8e08a")
const YELLOW: Color = Color("f2c14e")
const ORANGE: Color = Color("e07a2a")
const RED: Color = Color("e8433f")
const WIDTH: int = 132
const HEIGHT: int = 50

const GLYPHS: Dictionary[String, Array] = {
	"L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
	"-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
	"R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
	"E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
	"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
}


func _initialize() -> void:
	var image: Image = Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	# 上の段「LOW-RES」は桃色のネオン、下の段「RIOT」は大きく、黄から赤へ。
	var top: Image = _word("LOW-RES", 2, [CREAM, PINK_LIGHT, MAGENTA])
	var bottom: Image = _word("RIOT", 3, [YELLOW_LIGHT, YELLOW, ORANGE, RED])
	_stamp(image, top, (WIDTH - top.get_width()) / 2, 2)
	_stamp(image, bottom, (WIDTH - bottom.get_width()) / 2, 22)
	# 走査線がずれたような横の切れ目を数本入れる (古い画面の乱れ)。
	for row: int in [9, 33, 38]:
		_shift_row(image, row, 2)
	image.save_png(OUT)
	quit()


## 1語を描く。scale 倍の点で、色は上から下へ colors の順に変える。水色の影と暗い輪郭を付ける。
func _word(text: String, scale: int, colors: Array[Color]) -> Image:
	var glyph_width: int = 5 * scale
	var gap: int = scale
	var width: int = text.length() * (glyph_width + gap) - gap + 4
	var height: int = 7 * scale + 4
	var fill: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	for index: int in text.length():
		var rows: Array = GLYPHS[text[index]]
		for y: int in 7:
			var color: Color = colors[mini(y * colors.size() / 7, colors.size() - 1)]
			for x: int in 5:
				if (rows[y] as String)[x] == "1":
					fill.fill_rect(Rect2i(1 + index * (glyph_width + gap) + x * scale, 1 + y * scale, scale, scale), color)
	var result: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	# 影: 右下へずらした水色
	for y: int in height:
		for x: int in width:
			if fill.get_pixel(x, y).a > 0.0 and x + 2 < width and y + 2 < height:
				result.set_pixel(x + 2, y + 2, CYAN)
	# 輪郭: 文字のまわり1点を暗くする
	for y: int in height:
		for x: int in width:
			if fill.get_pixel(x, y).a > 0.0:
				for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var at: Vector2i = Vector2i(x, y) + offset
					if at.x >= 0 and at.y >= 0 and at.x < width and at.y < height and fill.get_pixelv(at).a == 0.0:
						result.set_pixelv(at, DARK)
	for y: int in height:
		for x: int in width:
			if fill.get_pixel(x, y).a > 0.0:
				result.set_pixel(x, y, fill.get_pixel(x, y))
	return result


func _stamp(target: Image, source: Image, x: int, y: int) -> void:
	target.blend_rect(source, Rect2i(Vector2i.ZERO, source.get_size()), Vector2i(x, y))


func _shift_row(image: Image, row: int, amount: int) -> void:
	var line: Image = image.get_region(Rect2i(0, row, WIDTH, 1))
	image.fill_rect(Rect2i(0, row, WIDTH, 1), Color(0, 0, 0, 0))
	image.blit_rect(line, Rect2i(0, 0, WIDTH - amount, 1), Vector2i(amount, row))
