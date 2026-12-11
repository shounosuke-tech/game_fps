extends RefCounted
## 銃のドット絵を作るための、箱と円柱で組んだ立体。tools/generate_guns.gd が使う。
## 銃の向き: x が銃口の方、y が上、z が銃の右側。単位は m。
## 立体を光線で調べて1ドットずつ色を決め、色の段を限り、縁を描いてドット絵にする。

const BOX: int = 0
## 局所の x 軸に沿った円柱
const CYLINDER: int = 1

## 材質ごとの色の段 (暗い方から)。GDD の銃用のパレット
const MATERIALS: Dictionary = {
	"metal": [Color("16141c"), Color("2a2734"), Color("45414f"), Color("6e6a7a")],
	"black": [Color("0a0a12"), Color("16141c"), Color("2a2734"), Color("45414f")],
	"wood": [Color("3e2418"), Color("5e3622"), Color("8a5532"), Color("b07a48")],
	"brass": [Color("6e4a1c"), Color("a8772e"), Color("d9a848"), Color("f2c14e")],
	"glove": [Color("0a0a12"), Color("2b2440"), Color("544a78"), Color("7a70a0")],
	"shell": [Color("6e1c1a"), Color("a82e2a"), Color("e8433f"), Color("f08070")],
	"lens": [Color("0a0a12"), Color("2b5a58"), Color("4fb8a8"), Color("f4f0e0")],
	"silver": [Color("2a2734"), Color("6e6a7a"), Color("b0acbc"), Color("f4f0e0")],
	# 光る部品は暗い面でも暗くしない (明るい2色だけ)
	"glow_cyan": [Color("3fd0d8"), Color("3fd0d8"), Color("b0f4f4"), Color("b0f4f4")],
	"glow_pink": [Color("f05ad0"), Color("f05ad0"), Color("f8a8e8"), Color("f8a8e8")],
	"glow_red": [Color("e8433f"), Color("e8433f"), Color("f08070"), Color("f08070")],
}
const OUTLINE: Color = Color("0a0a12")
## 光の向き (カメラから見た向き。左上の手前から当たる)
const LIGHT: Vector3 = Vector3(-0.45, 0.8, 0.4)
## 色の段の境目 (光の当たり具合 0〜1)
const STEPS: Array[float] = [0.3, 0.55, 0.85]


class Part:
	var kind: int
	var xform: Transform3D
	var inv: Transform3D
	## 箱: 半分の大きさ。円柱: x は長さの半分、y は半径
	var half: Vector3
	var material: String
	var id: int


var parts: Array[Part] = []
## これから足す部品の置き方。手や握りなど、傾いた部品をまとめて置くときに変える
var frame: Transform3D = Transform3D.IDENTITY
## カメラからこの距離 (m) より近い所は描かない (遠近のある絵だけ)
var near: float = 0.0


## これから足す部品を、origin に置き、degrees だけ傾けた向きで置く。
func at(origin: Vector3, degrees: Vector3 = Vector3.ZERO) -> void:
	var radians: Vector3 = Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))
	frame = Transform3D(Basis.from_euler(radians), origin)


## 箱を足す。center は中心、size は大きさ、degrees は x, y, z 軸まわりの回転 (度)。
func box(material: String, center: Vector3, size: Vector3, degrees: Vector3 = Vector3.ZERO) -> void:
	_add(BOX, material, center, size / 2.0, degrees)


## x 軸に沿った円柱を足す。
func cylinder(material: String, center: Vector3, length: float, radius: float, degrees: Vector3 = Vector3.ZERO) -> void:
	_add(CYLINDER, material, center, Vector3(length / 2.0, radius, radius), degrees)


func _add(kind: int, material: String, center: Vector3, half: Vector3, degrees: Vector3) -> void:
	var part: Part = Part.new()
	part.kind = kind
	var radians: Vector3 = Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))
	part.xform = frame * Transform3D(Basis.from_euler(radians), center)
	part.inv = part.xform.affine_inverse()
	part.half = half
	part.material = material
	part.id = parts.size()
	parts.append(part)


## カメラから見た銃の置き方。gun_origin は銃の原点のカメラでの位置、degrees は (左右, 上下, ひねり)。
## カメラは原点から -z を見る。銃の x (銃口) がカメラの -z、銃の z (右側) がカメラの x になる向きが基本。
static func place(gun_origin: Vector3, degrees: Vector3) -> Transform3D:
	var base: Basis = Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0))
	var turn: Basis = Basis.from_euler(Vector3(deg_to_rad(degrees.y), deg_to_rad(degrees.x), deg_to_rad(degrees.z)))
	return Transform3D(turn * base, gun_origin)


## 遠近のある絵。focal は焦点距離 (ドット)。画面の中心が (width/2, height/2)。
func render(width: int, height: int, camera_from_gun: Transform3D, focal: float) -> Image:
	return _render(width, height, camera_from_gun, focal, 0.0)


## 遠近のない絵 (床に置いた銃の横向きなど)。scale は 1m あたりのドット。
func render_flat(width: int, height: int, camera_from_gun: Transform3D, scale: float) -> Image:
	return _render(width, height, camera_from_gun, 0.0, scale)


## 銃の点をカメラの絵のドットに写す。
static func project(point: Vector3, width: int, height: int, camera_from_gun: Transform3D, focal: float) -> Vector2:
	var p: Vector3 = camera_from_gun * point
	return Vector2(width / 2.0 + focal * p.x / -p.z, height / 2.0 - focal * p.y / -p.z)


func _render(width: int, height: int, camera_from_gun: Transform3D, focal: float, scale: float) -> Image:
	var gun_from_camera: Transform3D = camera_from_gun.affine_inverse()
	var light: Vector3 = LIGHT.normalized()
	var ids: PackedInt32Array = PackedInt32Array()
	ids.resize(width * height)
	ids.fill(-1)
	var depths: PackedFloat32Array = PackedFloat32Array()
	depths.resize(width * height)
	var shades: PackedInt32Array = PackedInt32Array()
	shades.resize(width * height)
	for y: int in height:
		for x: int in width:
			var origin: Vector3
			var direction: Vector3
			var sx: float = x + 0.5 - width / 2.0
			var sy: float = height / 2.0 - (y + 0.5)
			if focal > 0.0:
				origin = Vector3.ZERO
				direction = Vector3(sx / focal, sy / focal, -1.0)
			else:
				origin = Vector3(sx / scale, sy / scale, 10.0)
				direction = Vector3(0, 0, -1)
			var gun_origin: Vector3 = gun_from_camera * origin
			var gun_direction: Vector3 = gun_from_camera.basis * direction
			var best: float = INF
			var best_part: Part = null
			var best_normal: Vector3 = Vector3.ZERO
			for part: Part in parts:
				var o: Vector3 = part.inv * gun_origin
				var d: Vector3 = part.inv.basis * gun_direction
				var hit: Array = _hit_box(o, d, part.half) if part.kind == BOX else _hit_cylinder(o, d, part.half)
				if not hit.is_empty() and hit[0] < best and (focal <= 0.0 or hit[0] >= near):
					best = hit[0]
					best_part = part
					best_normal = hit[1]
			if best_part == null:
				continue
			var normal: Vector3 = (camera_from_gun.basis * (best_part.xform.basis * best_normal)).normalized()
			var lit: float = clampf(normal.dot(light) * 0.7 + 0.42, 0.0, 1.0)
			var step: int = 0
			for threshold: float in STEPS:
				if lit > threshold:
					step += 1
			var index: int = y * width + x
			ids[index] = best_part.id
			depths[index] = best
			shades[index] = step
	var image: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	for y: int in height:
		for x: int in width:
			var index: int = y * width + x
			var id: int = ids[index]
			if id < 0:
				# 外側の縁: 空いたドットの上下左右に絵があれば、縁の色にする。
				for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = x + offset.x
					var ny: int = y + offset.y
					if nx >= 0 and ny >= 0 and nx < width and ny < height and ids[ny * width + nx] >= 0:
						image.set_pixel(x, y, OUTLINE)
						break
				continue
			var ramp: Array = MATERIALS[parts[id].material]
			var step: int = shades[index]
			# 内側の縁: 隣が別の部品で、こちらが奥なら、いちばん暗い段にする。
			for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + offset.x
				var ny: int = y + offset.y
				if nx < 0 or ny < 0 or nx >= width or ny >= height:
					continue
				var other: int = ids[ny * width + nx]
				if other >= 0 and other != id and depths[ny * width + nx] < depths[index] - 0.004:
					step = 0
			image.set_pixel(x, y, ramp[step])
	return image


## 原点が中心、半分の大きさ half の箱。[距離, 面の向き] か、当たらなければ空。
static func _hit_box(o: Vector3, d: Vector3, half: Vector3) -> Array:
	var t_near: float = -INF
	var t_far: float = INF
	var normal: Vector3 = Vector3.ZERO
	for axis: int in 3:
		if absf(d[axis]) < 1e-9:
			if absf(o[axis]) > half[axis]:
				return []
			continue
		var t1: float = (-half[axis] - o[axis]) / d[axis]
		var t2: float = (half[axis] - o[axis]) / d[axis]
		var sign: float = -1.0
		if t1 > t2:
			var swap: float = t1
			t1 = t2
			t2 = swap
			sign = 1.0
		if t1 > t_near:
			t_near = t1
			normal = Vector3.ZERO
			normal[axis] = sign
		t_far = minf(t_far, t2)
		if t_near > t_far:
			return []
	if t_near < 0.0:
		return []
	return [t_near, normal]


## x 軸に沿った円柱 (長さの半分 half.x、半径 half.y)。
static func _hit_cylinder(o: Vector3, d: Vector3, half: Vector3) -> Array:
	var radius: float = half.y
	var best: float = INF
	var normal: Vector3 = Vector3.ZERO
	var a: float = d.y * d.y + d.z * d.z
	if a > 1e-12:
		var b: float = 2.0 * (o.y * d.y + o.z * d.z)
		var c: float = o.y * o.y + o.z * o.z - radius * radius
		var disc: float = b * b - 4.0 * a * c
		if disc >= 0.0:
			var t: float = (-b - sqrt(disc)) / (2.0 * a)
			if t >= 0.0 and absf(o.x + t * d.x) <= half.x:
				best = t
				var p: Vector3 = o + d * t
				normal = Vector3(0, p.y, p.z).normalized()
	if absf(d.x) > 1e-9:
		for side: float in [-1.0, 1.0]:
			var t: float = (side * half.x - o.x) / d.x
			if t >= 0.0 and t < best:
				var p: Vector3 = o + d * t
				if p.y * p.y + p.z * p.z <= radius * radius:
					best = t
					normal = Vector3(side, 0, 0)
	if best == INF:
		return []
	return [best, normal]
