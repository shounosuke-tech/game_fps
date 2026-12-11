class_name Beam
extends MeshInstance3D
## 撃った弾の通り道に出す光の筋 (レーザー、跳ね返る弾)。細い箱を区間の長さに伸ばし、細くなって消える。

var _width: float = 0.04
var _time: float = 0.1
var _left: float = 0.0


## parent の下に、from から to への筋を出す。筋は世界の座標に置く (撃った人が動いてもその場に残る)。
static func spawn(parent: Node, from: Vector3, to: Vector3, color: Color, width: float, time: float) -> Beam:
	var beam: Beam = Beam.new()
	beam.top_level = true
	parent.add_child(beam)
	beam.start(from, to, color, width, time)
	return beam


func start(from: Vector3, to: Vector3, color: Color, width: float, time: float) -> void:
	_width = width
	_time = time
	_left = time
	var length: float = from.distance_to(to)
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1.0, 1.0, maxf(length, 0.01))
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = color
	box.material = look
	mesh = box
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var middle: Vector3 = (from + to) * 0.5
	var up: Vector3 = Vector3.UP if absf(from.direction_to(to).y) < 0.99 else Vector3.RIGHT
	global_transform = Transform3D(Basis.IDENTITY, middle)
	if length > 0.001:
		look_at(to, up)
	_apply_width()


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	_apply_width()


## 残り時間に合わせて細くする。
func _apply_width() -> void:
	var size: float = _width * clampf(_left / _time, 0.0, 1.0)
	scale = Vector3(maxf(size, 0.001), maxf(size, 0.001), 1.0)
