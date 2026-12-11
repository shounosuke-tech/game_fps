class_name MapPreview
extends Control
## マップ選びの横に出す、マップを上から見た小さな絵 (1m 1ドット)。高い物ほど明るい。
## 絵はマップの場面の形から作り、マップごとに覚えておく。

## 欄の大きさ (ドット)。マップは 48m 四方ほどなので、縮めずに入る
const SIZE: Vector2 = Vector2(50, 50)
const FRAME: Color = Color("544a78")
const DARK: Color = Color("0a0a12")

## マップの場面の場所ごとに作った絵
static var _cache: Dictionary[String, ImageTexture] = {}


## 出している絵
var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_map(info: VersusMapInfo) -> void:
	texture = overview_texture(info) if info else null


## マップの全体の絵。初めて使うときに、場面を (木に入れずに) 作って形を調べる。
static func overview_texture(info: VersusMapInfo) -> ImageTexture:
	var key: String = info.scene.resource_path
	if not _cache.has(key):
		var root: Node = info.scene.instantiate()
		var layout: MapLayout = MapLayout.from_scene(root, MapLayout.OVERVIEW_CELL_SIZE)
		root.free()
		_cache[key] = ImageTexture.create_from_image(layout.overview())
	return _cache[key]


func _draw() -> void:
	# 暗い板の上に、絵を真ん中に置き、枠で囲む。
	draw_rect(Rect2(Vector2.ZERO, size), Color(DARK, 0.8))
	if texture:
		draw_texture(texture, ((size - texture.get_size()) * 0.5).floor())
	draw_rect(Rect2(0, 0, size.x, 1), FRAME)
	draw_rect(Rect2(0, size.y - 1, size.x, 1), FRAME)
	draw_rect(Rect2(0, 0, 1, size.y), FRAME)
	draw_rect(Rect2(size.x - 1, 0, 1, size.y), FRAME)
