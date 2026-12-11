class_name Minimap
extends Control
## 対戦の画面の左上に出すミニマップ。自分を真ん中に置き、自分の向いている向きを上にして回す。
## 他の人 (敵) は出さない。拾える落ちている銃は + の印で出す。地形は MapLayout の、足の高さから見た絵 (壁、低い物、床、下の階)。

const YELLOW: Color = Color("f2c14e")
const DARK: Color = Color("0a0a12")
const FRAME: Color = Color("544a78")
## 落ちている銃の印 (+ の形)。高さが違う階の銃は暗い色
const GUN_COLOR: Color = Color("4fb8a8")
const GUN_OTHER_LEVEL_COLOR: Color = Color("2b5a58")
## 銃の高さが、足の高さからこれ (m) 以上違えば、違う階として暗く出す
const GUN_LEVEL_GAP: float = 1.5
## 1m あたりのドット
const PIXELS_PER_METER: float = 2.0
## 自分の印 (上を向いた矢印)。行ごとの [上からの位置, 左端, 幅] (ドット、真ん中から)
const ARROW_ROWS: Array[Vector3i] = [
	Vector3i(-2, 0, 1),
	Vector3i(-1, -1, 3),
	Vector3i(0, -2, 5),
	Vector3i(1, -2, 2),
	Vector3i(1, 1, 2),
]
## 絵を作り直す、足の高さの区切り (m)
const LEVEL_STEP: float = 0.5

## 映すマップ。null なら何も出さない
var layout: MapLayout:
	set(value):
		layout = value
		_textures.clear()
## 真ん中に置く人 (自分)
var player: Player

## 足の高さの区切りごとに作った絵
var _textures: Dictionary[float, ImageTexture] = {}
## 最後に床に立っていた高さ。跳んでいる間は絵を変えない
var _level: float = 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_delta: float) -> void:
	visible = layout != null and is_instance_valid(player)
	if not visible:
		return
	if player.is_on_floor() or player.health <= 0:
		_level = snappedf(player.global_position.y, LEVEL_STEP)
	queue_redraw()


## 世界の位置 (xz) が、ミニマップのどこに出るか (この欄の中の座標)。自分が真ん中、向いている向きが上。
func to_map(world: Vector2) -> Vector2:
	return _world_to_map().basis_xform(world) + _world_to_map().origin


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(DARK, 0.75))
	if layout == null or not is_instance_valid(player):
		return
	# 格子のます目 (1ます1ドットの絵) を、世界の位置へ、そこから画面へ写す。
	var grid_to_world: Transform2D = Transform2D(0.0, Vector2(layout.cell, layout.cell), 0.0, layout.origin)
	draw_set_transform_matrix(_world_to_map() * grid_to_world)
	draw_texture(_texture(), Vector2.ZERO)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for mark: Array in gun_marks():
		var at: Vector2 = (mark[0] as Vector2).round()
		var color: Color = GUN_COLOR if mark[1] else GUN_OTHER_LEVEL_COLOR
		draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 1)), color)
		draw_rect(Rect2(at + Vector2(0, -1), Vector2(1, 3)), color)
	var center: Vector2 = (size * 0.5).floor()
	for row: Vector3i in ARROW_ROWS:
		draw_rect(Rect2(center + Vector2(row.y, row.x), Vector2(row.z, 1)), YELLOW)
	# 枠 (1ドットの線を4本)
	draw_rect(Rect2(0, 0, size.x, 1), FRAME)
	draw_rect(Rect2(0, size.y - 1, size.x, 1), FRAME)
	draw_rect(Rect2(0, 0, 1, size.y), FRAME)
	draw_rect(Rect2(size.x - 1, 0, 1, size.y), FRAME)


## 拾える落ちている銃の印。[この欄の中の位置, 自分と同じ階なら true] の配列。
func gun_marks() -> Array[Array]:
	var marks: Array[Array] = []
	if not is_inside_tree() or not is_instance_valid(player):
		return marks
	for node: Node in get_tree().get_nodes_in_group("gun_pickups"):
		var gun: GunPickup = node as GunPickup
		if gun == null or not gun.is_available():
			continue
		var at: Vector3 = gun.global_position
		var same_level: bool = absf(at.y - player.global_position.y) < GUN_LEVEL_GAP
		marks.append([to_map(Vector2(at.x, at.z)), same_level])
	return marks


## 世界の xz から、この欄の中の座標への変換。
func _world_to_map() -> Transform2D:
	var yaw: float = player.yaw
	# 前 (Vector3.FORWARD を yaw だけ回した向き) が上、右が右になるように回す。
	var right: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var forward: Vector2 = Vector2(-sin(yaw), -cos(yaw))
	var x_axis: Vector2 = Vector2(right.x, -forward.x) * PIXELS_PER_METER
	var y_axis: Vector2 = Vector2(right.y, -forward.y) * PIXELS_PER_METER
	var here: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	var turn: Transform2D = Transform2D(x_axis, y_axis, Vector2.ZERO)
	return Transform2D(x_axis, y_axis, (size * 0.5).floor() - turn.basis_xform(here))


func _texture() -> ImageTexture:
	if not _textures.has(_level):
		_textures[_level] = ImageTexture.create_from_image(layout.image(_level))
	return _textures[_level]
