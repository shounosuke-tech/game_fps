class_name CharacterPortrait
extends SubViewportContainer
## キャラクターを選ぶ画面の紹介の絵。対戦と同じ立体の体を、自分だけの小さな世界に立たせ、ゆっくり回して映す。
## 体は動かさない (simulate = false)。他の人の体の一覧 (グループ) には入れない。

const PLAYER_SCENE: PackedScene = preload("res://scenes/versus/versus_player.tscn")
## 回る速さ (ラジアン/秒)
const TURN_SPEED: float = 0.8
## 縦の画角 (度)
const FOV: float = 30.0
## 見下ろす角度 (ラジアン)
const LOOK_DOWN: float = 0.12
## 体の高さ (m、倍率 1.0 のとき) と、上下に残す余白の割合
const BODY_HEIGHT: float = 1.8
const MARGIN: float = 1.12
## 足元の台の大きさ (m)
const STAGE_RADIUS: float = 0.55
const STAGE_HEIGHT: float = 0.06
## 台のまわりの光る縁の幅 (m)
const RING_WIDTH: float = 0.06
## 体を置いてから、高さを測るまでの描画の回数
const FIT_DELAY_FRAMES: int = 3

var _viewport: SubViewport
var _camera: Camera3D
var _pivot: Node3D
var _stage: MeshInstance3D
var _ring: MeshInstance3D
var _body: Player
## 体の高さを測って映す距離を合わせ直すまでの、残りの描画の回数 (姿勢が付いてから測る)。負なら測らない
var _fit_frames: int = -1


func _init() -> void:
	stretch = true
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	# 背景は枠の色を透かして見せる。
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_viewport)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	_viewport.add_child(world)
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.current = true
	_viewport.add_child(_camera)
	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	_stage = MeshInstance3D.new()
	_stage.position.y = -STAGE_HEIGHT * 0.5
	_viewport.add_child(_stage)
	_ring = MeshInstance3D.new()
	_ring.position.y = -STAGE_HEIGHT * 0.75
	_viewport.add_child(_ring)


func _process(delta: float) -> void:
	_pivot.rotation.y = wrapf(_pivot.rotation.y + TURN_SPEED * delta, -PI, PI)
	if _fit_frames >= 0 and _body and _body.is_node_ready():
		_fit_frames -= 1
		if _fit_frames < 0:
			_aim(_measure_height())


## 高さ height (m) の体の全身が収まる距離から、少し見下ろして映す。
func _aim(height: float) -> void:
	var distance: float = height * MARGIN * 0.5 / tan(deg_to_rad(FOV * 0.5))
	_camera.position = Vector3(0.0, height * 0.5 + distance * sin(LOOK_DOWN), distance * cos(LOOK_DOWN))
	_camera.rotation = Vector3(-LOOK_DOWN, 0.0, 0.0)


## 見えている体 (銃を除く) のいちばん高い所 (m、足元から)。
func _measure_height() -> float:
	var top: float = 0.0
	for node: Node in _body.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if not mesh.is_visible_in_tree():
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		top = maxf(top, box.end.y - _pivot.global_position.y)
	return top if top > 0.0 else BODY_HEIGHT


## character の体を映す。
func show_character(character: CharacterSettings) -> void:
	if _body:
		_body.queue_free()
		_body = null
	if character == null:
		return
	var body: Player = PLAYER_SCENE.instantiate() as Player
	body.local = false
	body.simulate = false
	body.device_input = false
	body.character = character
	body.max_health = character.max_health
	for group: StringName in body.get_groups():
		body.remove_from_group(group)
	_body = body
	_pivot.add_child(body)
	_aim(BODY_HEIGHT * character.body_scale)
	# 体の形は、体が準備できてから測って合わせ直す。
	_fit_frames = FIT_DELAY_FRAMES
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = STAGE_RADIUS
	disc.bottom_radius = STAGE_RADIUS
	disc.height = STAGE_HEIGHT
	disc.radial_segments = 16
	disc.rings = 1
	disc.material = ToonPalette.make_material("metal")
	_stage.mesh = disc
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = STAGE_RADIUS + RING_WIDTH
	ring.bottom_radius = STAGE_RADIUS + RING_WIDTH
	ring.height = STAGE_HEIGHT * 0.5
	ring.radial_segments = 16
	ring.rings = 1
	ring.material = ToonPalette.make_material(character.accent_ramp)
	_ring.mesh = ring


## 映している体 (確かめるため)。
func body() -> Player:
	return _body
