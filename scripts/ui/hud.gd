extends Control
## 照準、命中の印、残弾、リロードの進み具合、手に持っている銃を描く。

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
## 3x5 ドットの斜線 (弾倉と予備の仕切り)
const SLASH: int = 0b001_001_010_100_100
const DIGIT_SCALE: int = 2
## 弾の数の右端と上端 (ドット)、弾倉・斜線・予備の間の空き
const AMMO_RIGHT: int = 312
const AMMO_TOP: int = 164
const AMMO_GAP: int = 2
## 開発中の起動 (デバッグ版) だけ、今の速さ (m/s) を左下に出す。数値の調整に使う。販売用の書き出しでは出ない
const SPEED_POSITION: Vector2 = Vector2(8, 150)
## 弾倉の弾を1発ずつの絵で描く上限。これより多い銃は数字で示す
const MAX_ROUND_ICONS: int = 10
## 熱の棒の幅 (ドット) と、黄色にする熱
const HEAT_BAR_WIDTH: int = 44
const HEAT_WARNING: float = 0.7
## スコープをのぞいたとき、丸い窓の半径 (ドット)
const SCOPE_RADIUS: int = 80

@export var weapon: Weapon
@export var player: Player

var show_speed: bool = OS.is_debug_build()

var _mark_left: float = 0.0
var _mark_color: Color = CREAM
var _mark_length: int = 4
var _hurt_left: float = 0.0
var _name_label: Label


func _ready() -> void:
	weapon.shot_landed.connect(_on_shot_landed)
	player.damaged.connect(_on_player_damaged)
	# 手に持っている銃の名前。弾の上に右寄せで出す。
	_name_label = Label.new()
	_name_label.theme = PauseMenu.make_theme()
	_name_label.position = Vector2(120, 146)
	_name_label.size = Vector2(166, 14)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_name_label.add_theme_color_override("font_outline_color", DARK)
	_name_label.add_theme_constant_override("outline_size", 4)
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_label)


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

	if _is_scoped():
		_draw_scope(center)
	var state: WeaponState = weapon.state
	if state.is_reloading() and not weapon.holstered:
		draw_rect(Rect2(144, 102, 32, 4), DARK)
		draw_rect(Rect2(145, 103, roundf(30.0 * state.reload_progress()), 2), CREAM)
	_name_label.visible = weapon.equipped
	if weapon.equipped:
		_name_label.text = tr("WEAPON_FISTS" if weapon.holstered else weapon.settings.name_key)
		_draw_slots()
	if weapon.equipped and not weapon.holstered:
		_draw_ammo(state)

	_draw_health()
	if show_speed:
		_draw_speed()


## スコープをのぞいているか。
func _is_scoped() -> bool:
	return weapon.equipped and not weapon.holstered and weapon.settings.scope and player.aim_amount > 0.9


## スコープの丸い窓の外を暗くし、十字の線を描く。
func _draw_scope(center: Vector2) -> void:
	for y: int in 180:
		var dy: float = y + 0.5 - center.y
		var half: int = 0
		if absf(dy) < SCOPE_RADIUS:
			half = roundi(sqrt(SCOPE_RADIUS * SCOPE_RADIUS - dy * dy))
		var left: int = int(center.x) - half
		draw_rect(Rect2(0, y, left, 1), DARK)
		draw_rect(Rect2(int(center.x) + half, y, 320 - int(center.x) - half, 1), DARK)
	draw_rect(Rect2(center.x - SCOPE_RADIUS, center.y, SCOPE_RADIUS * 2, 1), DARK)
	draw_rect(Rect2(center.x, center.y - SCOPE_RADIUS, 1, SCOPE_RADIUS * 2), DARK)


## 持っている銃の枠 (1、2)。手に持っている枠は黄色、空の枠は暗く描く。
func _draw_slots() -> void:
	for slot: int in Loadout.SLOT_COUNT:
		var color: Color = DIM
		if weapon.loadout.slots[slot] != null:
			color = YELLOW if weapon.loadout.current == slot else CREAM
		_draw_number(slot + 1, Vector2(304 + slot * 10 - 2, 148), color)


## 弾倉と予備の弾。少ない弾倉は1発ずつの絵で、多い弾倉は数字で示す。
func _draw_ammo(state: WeaponState) -> void:
	if weapon.settings.uses_heat():
		_draw_heat(state)
		return
	# 「弾倉 / 予備」の順に、ひとまとまりで右寄せにする。
	var size_max: int = weapon.settings.magazine_size
	var empty_color: Color = RED if state.ammo == 0 else DIM
	var reserve_text: String = str(state.reserve)
	var reserve_left: int = AMMO_RIGHT - _text_width(reserve_text)
	var slash_left: int = reserve_left - AMMO_GAP - _text_width("/")
	var magazine_right: int = slash_left - AMMO_GAP
	if size_max <= MAX_ROUND_ICONS:
		for i: int in size_max:
			var at: Vector2 = Vector2(magazine_right - (size_max - i) * 6 + 2, AMMO_TOP)
			draw_rect(Rect2(at - Vector2.ONE, Vector2(6, 12)), DARK)
			if i < state.ammo:
				draw_rect(Rect2(at, Vector2(4, 10)), YELLOW)
			else:
				draw_rect(Rect2(at + Vector2(0, 8), Vector2(4, 2)), empty_color)
	else:
		_draw_number(state.ammo, Vector2(magazine_right, AMMO_TOP), YELLOW if state.ammo > 0 else RED)
	_draw_text("/", Vector2(reserve_left - AMMO_GAP, AMMO_TOP), DIM)
	# 予備の弾が尽きたら赤。
	_draw_number(state.reserve, Vector2(AMMO_RIGHT, AMMO_TOP), RED if state.reserve == 0 else CREAM)


## 熱で撃つ銃の、熱の棒。熱くなるほど黄、赤になり、熱くなりすぎて撃てない間は点滅する。
func _draw_heat(state: WeaponState) -> void:
	var at: Vector2 = Vector2(AMMO_RIGHT - HEAT_BAR_WIDTH, AMMO_TOP)
	draw_rect(Rect2(at - Vector2(2, 2), Vector2(HEAT_BAR_WIDTH + 4, 14)), DIM)
	draw_rect(Rect2(at - Vector2.ONE, Vector2(HEAT_BAR_WIDTH + 2, 12)), DARK)
	var color: Color = TEAL
	if state.overheated:
		color = RED if int(Time.get_ticks_msec() / 150) % 2 == 0 else DIM
	elif state.heat >= HEAT_WARNING:
		color = YELLOW
	draw_rect(Rect2(at, Vector2(roundf(HEAT_BAR_WIDTH * state.heat), 10)), color)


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


## 数字と小数点と斜線を、right_top を右上の角として右寄せで描く。
func _draw_text(text: String, right_top: Vector2, color: Color) -> void:
	var left: Vector2 = right_top - Vector2(_text_width(text), 0)
	for i: int in text.length():
		if text[i] == ".":
			var point: Vector2 = left + Vector2(0, 4 * DIGIT_SCALE)
			draw_rect(Rect2(point - Vector2.ONE, Vector2.ONE * (DIGIT_SCALE + 2)), DARK)
			draw_rect(Rect2(point, Vector2.ONE * DIGIT_SCALE), color)
			left.x += 2 * DIGIT_SCALE
			continue
		var bits: int = SLASH if text[i] == "/" else DIGITS[text.unicode_at(i) - 48]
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
