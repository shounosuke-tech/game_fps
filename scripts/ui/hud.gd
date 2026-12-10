extends Control
## 照準、命中の印、残弾、リロードの進み具合を描く。

const CREAM: Color = Color("f4f0e0")
const YELLOW: Color = Color("f2c14e")
const RED: Color = Color("e8433f")
const DIM: Color = Color("544a78")
const DARK: Color = Color("0a0a12")
const TEAL: Color = Color("4fb8a8")
const MARK_TIME: float = 0.15
const HURT_TIME: float = 0.25
const HEALTH_BLOCKS: int = 10
## 3x5 ドットの数字。1行が3ビットで、上の行から順に並ぶ。
const DIGITS: Array[int] = [
	0b111_101_101_101_111, 0b010_110_010_010_111, 0b111_001_111_100_111, 0b111_001_111_001_111,
	0b101_101_111_001_001, 0b111_100_111_001_111, 0b111_100_111_101_111, 0b111_001_010_010_010,
	0b111_101_111_101_111, 0b111_101_111_001_111,
]
const DIGIT_SCALE: int = 2
## 開発中の起動 (デバッグ版) だけ、今の速さ (m/s) を左下に出す。数値の調整に使う。販売用の書き出しでは出ない
const SPEED_POSITION: Vector2 = Vector2(8, 150)

@export var weapon: Weapon
@export var player: Player

var show_speed: bool = OS.is_debug_build()

var _mark_left: float = 0.0
var _mark_color: Color = CREAM
var _mark_length: int = 4
var _hurt_left: float = 0.0


func _ready() -> void:
	weapon.shot_landed.connect(_on_shot_landed)
	player.damaged.connect(_on_player_damaged)


func _process(delta: float) -> void:
	_mark_left = maxf(_mark_left - delta, 0.0)
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	var center: Vector2 = Vector2(160, 90)
	# 画面の中心は4ドットの境目にあるため、2x2 の点で示す。
	draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), DARK)
	draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), CREAM)
	if _mark_left > 0.0:
		for i: int in range(4, 4 + _mark_length):
			for corner: Vector2 in [Vector2(i, i), Vector2(-i - 1, i), Vector2(i, -i - 1), Vector2(-i - 1, -i - 1)]:
				draw_rect(Rect2(center + corner, Vector2.ONE), _mark_color)

	var state: WeaponState = weapon.state
	if state.is_reloading():
		draw_rect(Rect2(144, 102, 32, 4), DARK)
		draw_rect(Rect2(145, 103, roundf(30.0 * state.reload_progress()), 2), CREAM)
	var size_max: int = weapon.settings.magazine_size if weapon.equipped else 0
	for i: int in size_max:
		var at: Vector2 = Vector2(312 - (size_max - i) * 6, 164)
		draw_rect(Rect2(at - Vector2.ONE, Vector2(6, 12)), DARK)
		var empty_color: Color = RED if state.ammo == 0 else DIM
		if i < state.ammo:
			draw_rect(Rect2(at, Vector2(4, 10)), YELLOW)
		else:
			draw_rect(Rect2(at + Vector2(0, 8), Vector2(4, 2)), empty_color)
	if weapon.equipped:
		# 予備の弾の数を、弾倉の左に右寄せで示す。尽きたら赤。
		var reserve_color: Color = RED if state.reserve == 0 else CREAM
		_draw_number(state.reserve, Vector2(312 - size_max * 6 - 6, 164), reserve_color)

	_draw_health()
	if show_speed:
		_draw_speed()


## 今の水平の速さを、小数1桁で描く。
func _draw_speed() -> void:
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var text: String = "%.1f" % speed
	_draw_text(text, SPEED_POSITION + Vector2(_text_width(text), 0), CREAM)


## 数字を、right_top を右上の角として右寄せで描く。
func _draw_number(value: int, right_top: Vector2, color: Color) -> void:
	_draw_text(str(value), right_top, color)


func _text_width(text: String) -> int:
	var width: int = 0
	for i: int in text.length():
		width += 2 * DIGIT_SCALE if text[i] == "." else 4 * DIGIT_SCALE
	return width


## 数字と小数点を、right_top を右上の角として右寄せで描く。
func _draw_text(text: String, right_top: Vector2, color: Color) -> void:
	var left: Vector2 = right_top - Vector2(_text_width(text), 0)
	for i: int in text.length():
		if text[i] == ".":
			var point: Vector2 = left + Vector2(0, 4 * DIGIT_SCALE)
			draw_rect(Rect2(point - Vector2.ONE, Vector2.ONE * (DIGIT_SCALE + 2)), DARK)
			draw_rect(Rect2(point, Vector2.ONE * DIGIT_SCALE), color)
			left.x += 2 * DIGIT_SCALE
			continue
		var bits: int = DIGITS[text.unicode_at(i) - 48]
		for row: int in 5:
			for column: int in 3:
				if bits & (1 << (14 - row * 3 - column)):
					var dot: Vector2 = left + Vector2(column, row) * DIGIT_SCALE
					draw_rect(Rect2(dot - Vector2.ONE, Vector2.ONE * (DIGIT_SCALE + 2)), DARK)
		for row: int in 5:
			for column: int in 3:
				if bits & (1 << (14 - row * 3 - column)):
					draw_rect(Rect2(left + Vector2(column, row) * DIGIT_SCALE, Vector2.ONE * DIGIT_SCALE), color)
		left.x += 4 * DIGIT_SCALE


func _draw_health() -> void:
	var ratio: float = float(player.health) / player.max_health
	var filled: int = ceili(ratio * HEALTH_BLOCKS)
	draw_rect(Rect2(7, 163, HEALTH_BLOCKS * 6 + 1, 12), DARK)
	for i: int in HEALTH_BLOCKS:
		var block: Color = DIM
		if i < filled:
			block = RED if ratio <= 0.3 else TEAL
		draw_rect(Rect2(8 + i * 6, 164, 5, 10), block)
	# 被弾した直後は、画面の縁を赤く囲む。
	if _hurt_left > 0.0:
		var width: float = ceilf(8.0 * _hurt_left / HURT_TIME)
		draw_rect(Rect2(0, 0, 320, width), RED)
		draw_rect(Rect2(0, 180 - width, 320, width), RED)
		draw_rect(Rect2(0, 0, width, 180), RED)
		draw_rect(Rect2(320 - width, 0, width, 180), RED)


func _on_player_damaged() -> void:
	_hurt_left = HURT_TIME


func _on_shot_landed(damaged: bool, downed: bool, weak: bool) -> void:
	if damaged:
		_mark_left = MARK_TIME
		# 弱点は黄色で大きく、倒したときは赤で示す。
		_mark_length = 8 if weak else 4
		_mark_color = YELLOW if weak else CREAM
		if downed:
			_mark_color = RED
