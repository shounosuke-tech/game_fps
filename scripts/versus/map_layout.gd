class_name MapLayout
extends RefCounted
## マップを上から見た形。ミニマップと、マップ選びの小さな絵に使う。
## マップの当たりのある箱と円柱 (CSGBox3D、CSGCylinder3D) の形から、格子のます目ごとに、
## 物がある高さの範囲 (下端と上端の組) を計算しておく。物理の世界を使わないので、木に入れていない場面からも作れる。

## ます目の種類。ミニマップでは、自分の足の高さから見て決める
enum Cell { EMPTY, FLOOR, LOW, WALL }

## ミニマップのます目の大きさ (m)
const CELL_SIZE: float = 0.5
## マップ選びの絵のます目の大きさ (m)
const OVERVIEW_CELL_SIZE: float = 1.0
## 足の高さからこの高さ (m) までにある物は、低い物 (段や低い箱)。これより上から WALL_TO までにある物は壁
const LOW_FROM: float = 0.15
const WALL_FROM: float = 0.6
const WALL_TO: float = 2.0
## 足の高さよりこれ (m) より下にある床は、下の階として暗く描く
const FLOOR_BELOW: float = 1.0
## 全体の絵で、天井とみなす物の下端の高さ (m)。これより上の物は描かない
const OVERVIEW_CEILING: float = 4.0
## 全体の絵で、上端の高さの区切り (m): 床、低い物、高台、壁
const OVERVIEW_LOW: float = 0.15
const OVERVIEW_MID: float = 1.3
const OVERVIEW_HIGH: float = 3.2
## 色は GDD のパレットから
const COLOR_FLOOR: Color = Color("2b2440")
const COLOR_LOWER: Color = Color("16141c")
const COLOR_LOW: Color = Color("544a78")
const COLOR_MID: Color = Color("7a70a0")
const COLOR_WALL: Color = Color("b0acbc")

## 格子の左上 (x が最小、z が最小) の角の位置 (世界の xz)
var origin: Vector2 = Vector2.ZERO
var width: int = 0
var depth: int = 0
var cell: float = CELL_SIZE
## ます目ごとの、物がある高さの範囲。[下端, 上端, 下端, 上端, ...]
var _columns: Array[PackedFloat32Array] = []


## マップの場面 root から作る。root は木に入っていなくてよい。位置は root から見た座標 (マップは原点に置く)。
static func from_scene(root: Node, cell_size: float = CELL_SIZE) -> MapLayout:
	var layout: MapLayout = MapLayout.new()
	layout.cell = cell_size
	var solids: Array[Array] = []
	var bounds: Rect2 = Rect2()
	var first: bool = true
	for node: Node in root.find_children("*", "CSGShape3D", true, false):
		var shape: CSGShape3D = node as CSGShape3D
		if not shape.use_collision or not shape.visible:
			continue
		var half: Vector3
		var round_shape: bool = false
		if shape is CSGBox3D:
			half = (shape as CSGBox3D).size * 0.5
		elif shape is CSGCylinder3D:
			var cylinder: CSGCylinder3D = shape as CSGCylinder3D
			half = Vector3(cylinder.radius, cylinder.height * 0.5, cylinder.radius)
			round_shape = true
		else:
			continue
		var xform: Transform3D = _transform_in(shape, root)
		var footprint: Rect2 = _footprint(xform, half)
		bounds = footprint if first else bounds.merge(footprint)
		first = false
		solids.append([xform, half, round_shape, footprint])
	layout._fill(solids, bounds)
	return layout


## 世界の位置 (xz) がある、ます目の番号。
func cell_of(world: Vector2) -> Vector2i:
	return Vector2i(floori((world.x - origin.x) / cell), floori((world.y - origin.y) / cell))


## ます目の、物がある高さの範囲。格子の外なら空。
func column(at: Vector2i) -> PackedFloat32Array:
	if at.x < 0 or at.y < 0 or at.x >= width or at.y >= depth:
		return PackedFloat32Array()
	return _columns[at.y * width + at.x]


## 足の高さ feet から見た、ます目の種類。
func cell_kind(at: Vector2i, feet: float) -> Cell:
	var spans: PackedFloat32Array = column(at)
	var kind: Cell = Cell.EMPTY
	for index: int in range(0, spans.size(), 2):
		var bottom: float = spans[index]
		var top: float = spans[index + 1]
		if bottom < feet + WALL_TO and top > feet + WALL_FROM:
			return Cell.WALL
		if bottom < feet + WALL_FROM and top > feet + LOW_FROM:
			kind = Cell.LOW
		elif kind == Cell.EMPTY and top <= feet + LOW_FROM and top >= feet - FLOOR_BELOW:
			kind = Cell.FLOOR
	return kind


## 足の高さ feet から見た絵。1ます1ドット、左上が origin。何もない所 (下の階や外) は暗い色か透明。
func image(feet: float) -> Image:
	var picture: Image = Image.create_empty(maxi(width, 1), maxi(depth, 1), false, Image.FORMAT_RGBA8)
	for z: int in depth:
		for x: int in width:
			var color: Color = Color.TRANSPARENT
			match cell_kind(Vector2i(x, z), feet):
				Cell.FLOOR:
					color = COLOR_FLOOR
				Cell.LOW:
					color = COLOR_LOW
				Cell.WALL:
					color = COLOR_WALL
				Cell.EMPTY:
					if not column(Vector2i(x, z)).is_empty():
						color = COLOR_LOWER
			picture.set_pixel(x, z, color)
	return picture


## マップ全体を上から見た絵。高い物ほど明るい。天井は描かない。
func overview() -> Image:
	var picture: Image = Image.create_empty(maxi(width, 1), maxi(depth, 1), false, Image.FORMAT_RGBA8)
	for z: int in depth:
		for x: int in width:
			var spans: PackedFloat32Array = column(Vector2i(x, z))
			var top: float = -INF
			for index: int in range(0, spans.size(), 2):
				if spans[index] < OVERVIEW_CEILING:
					top = maxf(top, spans[index + 1])
			var color: Color = Color.TRANSPARENT
			if top > OVERVIEW_HIGH:
				color = COLOR_WALL
			elif top > OVERVIEW_MID:
				color = COLOR_MID
			elif top > OVERVIEW_LOW:
				color = COLOR_LOW
			elif top > -INF:
				color = COLOR_FLOOR
			picture.set_pixel(x, z, color)
	return picture


func _fill(solids: Array[Array], bounds: Rect2) -> void:
	origin = bounds.position
	width = ceili(bounds.size.x / cell)
	depth = ceili(bounds.size.y / cell)
	_columns.resize(width * depth)
	for index: int in _columns.size():
		_columns[index] = PackedFloat32Array()
	for solid: Array in solids:
		var xform: Transform3D = solid[0]
		var inverse: Transform3D = xform.affine_inverse()
		var half: Vector3 = solid[1]
		var round_shape: bool = solid[2]
		var footprint: Rect2 = solid[3]
		var from: Vector2i = cell_of(footprint.position).clamp(Vector2i.ZERO, Vector2i(width - 1, depth - 1))
		var to: Vector2i = cell_of(footprint.end).clamp(Vector2i.ZERO, Vector2i(width - 1, depth - 1))
		for z: int in range(from.y, to.y + 1):
			for x: int in range(from.x, to.x + 1):
				var center: Vector2 = origin + (Vector2(x, z) + Vector2(0.5, 0.5)) * cell
				var span: Vector2 = _vertical_span(inverse, half, round_shape, center)
				if span.x < span.y:
					var spans: PackedFloat32Array = _columns[z * width + x]
					spans.append(span.x)
					spans.append(span.y)
					_columns[z * width + x] = spans


## 世界の位置 (xz) を通る縦の線が、形の中にある高さの範囲 (下端, 上端)。通らなければ下端 > 上端。
static func _vertical_span(inverse: Transform3D, half: Vector3, round_shape: bool, at: Vector2) -> Vector2:
	var start: Vector3 = inverse * Vector3(at.x, 0.0, at.y)
	var up: Vector3 = inverse.basis * Vector3.UP
	var low: float = -INF
	var high: float = INF
	if round_shape:
		# 円柱は立っている物だけを扱う (横の広がりは円で調べる)。
		if Vector2(start.x, start.z).length() > half.x:
			return Vector2(1.0, 0.0)
	for axis: int in 3:
		if round_shape and axis != 1:
			continue
		if absf(up[axis]) < 0.000001:
			if absf(start[axis]) > half[axis]:
				return Vector2(1.0, 0.0)
			continue
		var a: float = (-half[axis] - start[axis]) / up[axis]
		var b: float = (half[axis] - start[axis]) / up[axis]
		low = maxf(low, minf(a, b))
		high = minf(high, maxf(a, b))
	return Vector2(low, high)


## node の、root から見た置き方。
static func _transform_in(node: Node3D, root: Node) -> Transform3D:
	var xform: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent != null and parent != root:
		if parent is Node3D:
			xform = (parent as Node3D).transform * xform
		parent = parent.get_parent()
	return xform


## 形を上から見た範囲 (xz)。
static func _footprint(xform: Transform3D, half: Vector3) -> Rect2:
	var rect: Rect2 = Rect2()
	for corner: int in 8:
		var local: Vector3 = Vector3(
			half.x if corner & 1 else -half.x,
			half.y if corner & 2 else -half.y,
			half.z if corner & 4 else -half.z
		)
		var point: Vector3 = xform * local
		var flat: Vector2 = Vector2(point.x, point.z)
		rect = Rect2(flat, Vector2.ZERO) if corner == 0 else rect.expand(flat)
	return rect
