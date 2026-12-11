extends SceneTree
## 対戦のマップ2枚 (路地裏、屋上) の最初の形を組み立てて保存する。
## 作った後はエディタで直してよい。このスクリプトを実行し直すと、エディタでの変更は消えるので注意する。
## 実行: GODOT --headless --path . -s tools/build_versus_maps.gd

const NAV_SCRIPT: Script = preload("res://scripts/main/room_navigation.gd")
const GUN_PICKUP: PackedScene = preload("res://scenes/gun_pickup.tscn")
const WALL_TEX: Texture2D = preload("res://assets/textures/city_wall.png")
const FLOOR_TEX: Texture2D = preload("res://assets/textures/city_floor.png")
const CRATE_TEX: Texture2D = preload("res://assets/textures/city_crate.png")
const SCREEN_TEX: Texture2D = preload("res://assets/textures/city_screen.png")
const SMG: Resource = preload("res://config/weapons/smg.tres")
const RIFLE: Resource = preload("res://config/weapons/rifle.tres")
const SHOTGUN: Resource = preload("res://config/weapons/shotgun.tres")
const SNIPER: Resource = preload("res://config/weapons/sniper.tres")
const LASER: Resource = preload("res://config/weapons/laser.tres")
const RICOCHET: Resource = preload("res://config/weapons/ricochet.tres")
const CUTTER: Resource = preload("res://config/weapons/cutter.tres")
const LMG: Resource = preload("res://config/weapons/lmg.tres")

var _root: Node3D
var _materials: Dictionary[String, Material] = {}


func _initialize() -> void:
	_alley()
	_save("res://scenes/versus/maps/alley_01.tscn")
	_rooftop()
	_save("res://scenes/versus/maps/rooftop_01.tscn")
	quit()


# --- 路地裏 -------------------------------------------------------------
## 屋台の並ぶ細い路地裏。8m ごとの格子に建物を建て、間を幅 3m の路地にする。曲がり角が多く、近い撃ち合いになる。
## 真ん中と北東、南西の角は広場にして屋台を置く。いくつかの路地は柵でふさぎ、回り道を作る。
func _alley() -> void:
	_begin("Alley01", 40.0, Color("0a0a12"))
	var geometry: Node3D = _group("Geometry")
	var decor: Node3D = _group("Decor")
	_box(geometry, "Floor", Vector3(0, -0.25, 0), Vector3(44, 0.5, 44), "floor")
	for side: Array in [["WallNorth", Vector3(0, 4.5, -21.75), Vector3(44, 9, 0.5)], ["WallSouth", Vector3(0, 4.5, 21.75), Vector3(44, 9, 0.5)], ["WallWest", Vector3(-21.75, 4.5, 0), Vector3(0.5, 9, 44)], ["WallEast", Vector3(21.75, 4.5, 0), Vector3(0.5, 9, 44)]]:
		_box(geometry, side[0], side[1], side[2], "wall")
	var plazas: Array[Vector2i] = [Vector2i(2, 2), Vector2i(0, 4), Vector2i(4, 0)]
	var signs: Array[String] = ["neon_magenta", "neon_cyan", "neon_yellow"]
	for i: int in 5:
		for j: int in 5:
			if Vector2i(i, j) in plazas:
				continue
			var center: Vector3 = Vector3(-16 + 8 * i, 0, -16 + 8 * j)
			var height: float = 6.0 + (i * 7 + j * 3) % 4
			_box(geometry, "Building%d%d" % [i, j], center + Vector3(0, height * 0.5, 0), Vector3(5, height, 5), "wall")
			# 路地に向いた面に、縦長のネオンの看板と画面を付ける (当たりなし)。
			var face: int = (i + j * 2) % 4
			var normal: Vector3 = [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT][face]
			var at: Vector3 = center + normal * 2.52 + Vector3(0, 3.2, 0)
			var size: Vector3 = Vector3(0.6, 2.2, 0.04) if absf(normal.z) > 0.5 else Vector3(0.04, 2.2, 0.6)
			_box(decor, "Sign%d%d" % [i, j], at, size, signs[(i + j) % signs.size()], false)
			if (i + j) % 3 == 0:
				var screen_size: Vector3 = Vector3(3.0, 1.6, 0.04) if absf(normal.z) > 0.5 else Vector3(0.04, 1.6, 3.0)
				_box(decor, "Screen%d%d" % [i, j], center - normal * 2.52 + Vector3(0, 4.6, 0), screen_size, "screen", false)
	# 広場の屋台: カウンター (当たりあり) と、その上の日よけ (当たりなし)
	var stalls: Array[Array] = [
		[Vector3(0, 0, -3), 0.0], [Vector3(0, 0, 3), 0.0], [Vector3(-3, 0, 0), PI * 0.5], [Vector3(3, 0, 0), PI * 0.5],
		[Vector3(-17, 0, 15), 0.0], [Vector3(-14, 0, 18), PI * 0.5], [Vector3(17, 0, -15), 0.0], [Vector3(14, 0, -18), PI * 0.5],
	]
	for index: int in stalls.size():
		var at: Vector3 = stalls[index][0]
		var turned: bool = stalls[index][1] != 0.0
		var counter: Vector3 = Vector3(0.9, 1.1, 2.6) if turned else Vector3(2.6, 1.1, 0.9)
		var roof: Vector3 = Vector3(1.6, 0.1, 3.0) if turned else Vector3(3.0, 0.1, 1.6)
		_box(geometry, "Stall%d" % index, at + Vector3(0, 0.55, 0), counter, "crate")
		_box(decor, "Awning%d" % index, at + Vector3(0, 2.4, 0), roof, signs[index % signs.size()], false)
	# 路地をふさぐ柵 (高さ 4m。よじ登れない)
	_box(geometry, "Fence1", Vector3(-12, 2, 0), Vector3(3, 4, 0.3), "crate")
	_box(geometry, "Fence2", Vector3(4, 2, -8), Vector3(3, 4, 0.3), "crate")
	_box(geometry, "Fence3", Vector3(-4, 2, 12), Vector3(0.3, 4, 3), "crate")
	_box(geometry, "Fence4", Vector3(12, 2, 8), Vector3(0.3, 4, 3), "crate")
	# 路地の端の木箱 (隠れる場所)。通り道は 1.5m 以上残す
	for crate: Vector3 in [Vector3(-20.5, 0.5, -8), Vector3(-12.9, 0.5, 13), Vector3(4.9, 0.5, 2), Vector3(12.9, 0.5, -3), Vector3(20.5, 0.5, 6), Vector3(-6, 0.5, -20.5), Vector3(8, 0.5, 20.5)]:
		_box(geometry, "Crate%d" % geometry.get_child_count(), crate, Vector3(1, 1, 1), "crate")
	_spawns([
		Vector3(-20, 0, -20), Vector3(-4, 0, -20), Vector3(12, 0, -20), Vector3(20, 0, -4),
		Vector3(20, 0, 12), Vector3(4, 0, 20), Vector3(-12, 0, 20), Vector3(-20, 0, 4),
		Vector3(-12, 0, -12), Vector3(4, 0, -12), Vector3(12, 0, 4), Vector3(-4, 0, 12),
		Vector3(-4, 0, -4), Vector3(4, 0, 4), Vector3(16, 0, -16), Vector3(-16, 0, 16),
	])
	_guns([
		["ShotgunCenter", SHOTGUN, Vector3(0, 0, 0)],
		["ShotgunNE", SHOTGUN, Vector3(17, 0, -18)],
		["SmgSW", SMG, Vector3(-17, 0, 18)],
		["LmgWest", LMG, Vector3(-20, 0, -12)],
		["RifleEast", RIFLE, Vector3(20, 0, 20)],
		["RicochetNorth", RICOCHET, Vector3(-4, 0, -20)],
		["RicochetSouth", RICOCHET, Vector3(4, 0, 18)],
		["LaserWest", LASER, Vector3(-20, 0, 12)],
		["CutterEast", CUTTER, Vector3(12, 0, -12)],
	])


# --- 屋上 ---------------------------------------------------------------
## 雨の降るビルの屋上。北西と南東に高さ 3m の塔屋があり、坂で上れる (狙撃の場所)。
## 真ん中は低い障害物だけで見通しがよい。縁は低い手すりと、見えない高い壁で囲む。
func _rooftop() -> void:
	_begin("Rooftop01", 70.0, Color("0e1428"))
	var geometry: Node3D = _group("Geometry")
	var decor: Node3D = _group("Decor")
	_box(geometry, "Floor", Vector3(0, -0.25, 0), Vector3(48, 0.5, 32), "floor")
	for side: Array in [["RailNorth", Vector3(0, 0.5, -16.2), Vector3(48.8, 1.0, 0.4)], ["RailSouth", Vector3(0, 0.5, 16.2), Vector3(48.8, 1.0, 0.4)], ["RailWest", Vector3(-24.2, 0.5, 0), Vector3(0.4, 1.0, 32)], ["RailEast", Vector3(24.2, 0.5, 0), Vector3(0.4, 1.0, 32)]]:
		_box(geometry, side[0], side[1], side[2], "crate")
	# 落ちないための見えない壁
	for side: Array in [[Vector3(0, 5, -16.6), Vector3(50, 10, 0.4)], [Vector3(0, 5, 16.6), Vector3(50, 10, 0.4)], [Vector3(-24.6, 5, 0), Vector3(0.4, 10, 34)], [Vector3(24.6, 5, 0), Vector3(0.4, 10, 34)]]:
		_invisible_wall(side[0], side[1])
	# 塔屋 (上れる高台) と坂
	_box(geometry, "TowerNW", Vector3(-15, 1.5, -10), Vector3(10, 3, 8), "wall")
	_ramp(geometry, "RampNW", Vector3(-15, 0, 0), Vector3(0, 0, -1), 3.0, 6.0, 4.0)
	_box(geometry, "TowerSE", Vector3(15, 1.5, 10), Vector3(10, 3, 8), "wall")
	_ramp(geometry, "RampSE", Vector3(15, 0, 0), Vector3(0, 0, 1), 3.0, 6.0, 4.0)
	# 真ん中の小さな階段室 (上れる)、給水塔、室外機、天窓
	_box(geometry, "Stairwell", Vector3(0, 1.3, 0), Vector3(4, 2.6, 4), "wall")
	_cylinder(geometry, "TankWest", Vector3(-4, 1.75, -9), 1.4, 3.5)
	_cylinder(geometry, "TankEast", Vector3(6, 1.75, -11), 1.4, 3.5)
	for unit: Vector3 in [Vector3(-8, 0.7, 6), Vector3(2, 0.7, 5), Vector3(-19, 0.7, 8), Vector3(19, 0.7, -6), Vector3(9, 0.7, -3)]:
		_box(geometry, "AirUnit%d" % geometry.get_child_count(), unit, Vector3(2.5, 1.4, 2), "crate")
	for light: Vector3 in [Vector3(-2, 0.45, 10), Vector3(10, 0.45, -13), Vector3(-12, 0.45, -1)]:
		_box(geometry, "Skylight%d" % geometry.get_child_count(), light, Vector3(4, 0.9, 2), "screen")
	# 大きな広告板: 脚は当たりあり、画面は高い所で当たりなし
	_box(geometry, "BillboardLegWest", Vector3(-2, 3, 14.5), Vector3(0.4, 6, 0.4), "crate")
	_box(geometry, "BillboardLegEast", Vector3(6, 3, 14.5), Vector3(0.4, 6, 0.4), "crate")
	_box(decor, "Billboard", Vector3(2, 7.5, 14.6), Vector3(10, 4, 0.2), "screen", false)
	_box(decor, "BillboardFrame", Vector3(2, 9.6, 14.6), Vector3(10.4, 0.15, 0.25), "neon_magenta", false)
	# 塔屋の縁と手すりのネオン
	_box(decor, "TowerNWEdge", Vector3(-15, 3.02, -5.98), Vector3(10, 0.05, 0.05), "neon_cyan", false)
	_box(decor, "TowerSEEdge", Vector3(15, 3.02, 5.98), Vector3(10, 0.05, 0.05), "neon_cyan", false)
	_box(decor, "RailNorthLight", Vector3(0, 1.02, -16.2), Vector3(48.8, 0.04, 0.1), "neon_magenta", false)
	_box(decor, "RailSouthLight", Vector3(0, 1.02, 16.2), Vector3(48.8, 0.04, 0.1), "neon_magenta", false)
	# 遠くのビル (当たりなし): 暗い箱に、光る窓の画面
	var skyline: Array[Array] = [
		[Vector3(-30, 6, -26), Vector3(14, 24, 8)], [Vector3(-8, 10, -30), Vector3(12, 32, 8)], [Vector3(16, 4, -27), Vector3(16, 20, 8)],
		[Vector3(-22, 4, 27), Vector3(14, 20, 8)], [Vector3(4, 8, 30), Vector3(12, 28, 8)], [Vector3(28, 6, 26), Vector3(12, 24, 8)],
		[Vector3(-36, 2, 0), Vector3(8, 18, 20)], [Vector3(36, 6, -4), Vector3(8, 26, 18)],
	]
	for index: int in skyline.size():
		var at: Vector3 = skyline[index][0]
		var size: Vector3 = skyline[index][1]
		_box(decor, "Tower%d" % index, at, size, "wall", false)
		var toward: Vector3 = -at.normalized() * Vector3(1, 0, 1)
		var face: Vector3 = Vector3(0, 0, signf(toward.z) * (size.z * 0.5 + 0.03)) if absf(toward.z) > absf(toward.x) else Vector3(signf(toward.x) * (size.x * 0.5 + 0.03), 0, 0)
		var panel: Vector3 = Vector3(size.x * 0.6, size.y * 0.4, 0.04) if face.z != 0.0 else Vector3(0.04, size.y * 0.4, size.z * 0.6)
		_box(decor, "TowerScreen%d" % index, at + face + Vector3(0, size.y * 0.15, 0), panel, "screen", false)
	_rain()
	_spawns([
		Vector3(-22, 0, -2), Vector3(-22, 0, 12), Vector3(-14, 0, 13), Vector3(-4, 0, 13),
		Vector3(8, 0, 2), Vector3(22, 0, 2), Vector3(22, 0, -12), Vector3(12, 0, -14),
		Vector3(0, 0, -14), Vector3(-8, 0, -14), Vector3(-18, 3, -12), Vector3(18, 3, 12),
		Vector3(-6, 0, -3), Vector3(6, 0, 9), Vector3(-12, 0, 4), Vector3(13, 0, -6),
	])
	_guns([
		["SniperNW", SNIPER, Vector3(-13, 3, -9)],
		["SniperSE", SNIPER, Vector3(13, 3, 9)],
		["RifleWest", RIFLE, Vector3(-22, 0, 5)],
		["LmgEast", LMG, Vector3(22, 0, -5)],
		["SmgNorth", SMG, Vector3(0, 0, -11)],
		["ShotgunStairwell", SHOTGUN, Vector3(0, 2.6, 0)],
		["LaserSouth", LASER, Vector3(-10, 0, 10)],
		["RicochetNorthEast", RICOCHET, Vector3(16, 0, -9)],
		["CutterWest", CUTTER, Vector3(-6, 0, -3)],
	])


# --- 部品 ---------------------------------------------------------------


func _begin(root_name: String, fog_end: float, fog: Color) -> void:
	_root = Node3D.new()
	_root.name = root_name
	_materials.clear()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = fog
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.6
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = fog
	environment.fog_density = 1.0
	environment.fog_depth_begin = 8.0
	environment.fog_depth_end = fog_end
	var world: WorldEnvironment = WorldEnvironment.new()
	world.name = "Environment"
	world.environment = environment
	_add(_root, world)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.name = "Light"
	light.rotation = Vector3(-0.96, 0.52, 0)
	light.light_energy = 0.8
	_add(_root, light)
	var navigation: Node3D = Node3D.new()
	navigation.name = "Navigation"
	navigation.set_script(NAV_SCRIPT)
	var bake: NavigationMesh = NavigationMesh.new()
	bake.cell_height = 0.05
	bake.agent_height = 1.8
	bake.agent_max_climb = 0.3
	bake.agent_max_slope = 40.0
	navigation.set("bake_settings", bake)
	_add(_root, navigation)


func _group(group_name: String) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = group_name
	_add(_root, node)
	return node


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _root


func _box(parent: Node3D, box_name: String, at: Vector3, size: Vector3, look: String, solid: bool = true) -> CSGBox3D:
	var box: CSGBox3D = CSGBox3D.new()
	box.name = box_name
	box.position = at
	box.size = size
	box.use_collision = solid
	box.material = _material(look)
	_add(parent, box)
	return box


func _cylinder(parent: Node3D, cylinder_name: String, at: Vector3, radius: float, height: float) -> void:
	var cylinder: CSGCylinder3D = CSGCylinder3D.new()
	cylinder.name = cylinder_name
	cylinder.position = at
	cylinder.radius = radius
	cylinder.height = height
	cylinder.sides = 12
	cylinder.use_collision = true
	cylinder.material = _material("crate")
	_add(parent, cylinder)


## 坂。bottom は坂の下の端の真ん中 (床の高さ)、direction は上る向き。rise だけ上がり、run だけ進む。
func _ramp(parent: Node3D, ramp_name: String, bottom: Vector3, direction: Vector3, rise: float, run: float, width: float) -> void:
	var length: float = sqrt(rise * rise + run * run)
	var angle: float = atan2(rise, run)
	var box: CSGBox3D = CSGBox3D.new()
	box.name = ramp_name
	box.size = Vector3(width, 0.5, length)
	var yaw: float = atan2(-direction.x, -direction.z)
	box.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, angle)
	# 上の面の真ん中が、坂の中ほどの高さに来るように、厚みの半分だけ下げる。
	box.position = bottom + direction * run * 0.5 + Vector3(0, rise * 0.5, 0) - box.basis.y * 0.25
	box.use_collision = true
	box.material = _material("crate")
	_add(parent, box)


func _invisible_wall(at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Invisible%d" % _root.get_child_count()
	body.position = at
	_add(_root, body)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "Shape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	_add(body, shape)


## 復活地点。マップの真ん中を向かせる。
func _spawns(points: Array[Vector3]) -> void:
	var group: Node3D = _group("SpawnPoints")
	for index: int in points.size():
		var marker: Marker3D = Marker3D.new()
		marker.name = "Spawn%d" % (index + 1)
		var at: Vector3 = points[index]
		marker.position = at
		if Vector2(at.x, at.z).length() > 0.1:
			marker.rotation.y = atan2(at.x, at.z)
		_add(group, marker)
		marker.add_to_group("spawn_points", true)


func _guns(list: Array[Array]) -> void:
	var group: Node3D = _group("Guns")
	for entry: Array in list:
		var pickup: Node3D = GUN_PICKUP.instantiate() as Node3D
		pickup.name = entry[0]
		pickup.set("gun", entry[1])
		pickup.position = entry[2]
		_add(group, pickup)


func _rain() -> void:
	var rain: CPUParticles3D = CPUParticles3D.new()
	rain.name = "Rain"
	rain.position = Vector3(0, 14, 0)
	rain.amount = 700
	rain.lifetime = 0.9
	rain.preprocess = 1.0
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(30, 0.5, 22)
	rain.direction = Vector3(0.1, -1, 0)
	rain.spread = 2.0
	rain.gravity = Vector3(0, -10, 0)
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 18.0
	var drop: BoxMesh = BoxMesh.new()
	drop.size = Vector3(0.02, 0.5, 0.02)
	var look: StandardMaterial3D = StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color("4a64a0")
	drop.material = look
	rain.mesh = drop
	_add(_root, rain)


func _material(look: String) -> Material:
	if _materials.has(look):
		return _materials[look]
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	match look:
		"wall", "floor", "crate", "screen":
			material.albedo_texture = {"wall": WALL_TEX, "floor": FLOOR_TEX, "crate": CRATE_TEX, "screen": SCREEN_TEX}[look]
			material.uv1_triplanar = true
			material.uv1_world_triplanar = true
			material.uv1_scale = Vector3(0.5, 0.5, 0.5)
			material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			if look == "screen":
				material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.albedo_color = {"neon_magenta": Color("f05ad0"), "neon_cyan": Color("3fd0d8"), "neon_yellow": Color("f2c14e")}[look]
	_materials[look] = material
	return material


func _save(path: String) -> void:
	var scene: PackedScene = PackedScene.new()
	var result: int = scene.pack(_root)
	if result != OK:
		push_error("組み立てた場面をまとめられませんでした: %s" % path)
	ResourceSaver.save(scene, path)
	_root.free()
