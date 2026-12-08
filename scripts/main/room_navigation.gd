extends Node3D
## 敵が歩ける範囲を、起動時に部屋の形から計算する。部屋を編集しても作り直す手間がない。

## 敵の大きさなど、計算の条件
@export var bake_settings: NavigationMesh


func _ready() -> void:
	# 部屋の形ができるのを待つ。
	await get_tree().physics_frame
	await get_tree().physics_frame
	var geometry: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	for node: Node in get_parent().find_children("*", "CSGShape3D"):
		var block: CSGShape3D = node as CSGShape3D
		if block.use_collision and block.is_root_shape():
			geometry.add_faces(block.bake_collision_shape().get_faces(), block.global_transform)
	var mesh: NavigationMesh = bake_settings.duplicate() as NavigationMesh
	NavigationServer3D.bake_from_source_geometry_data(mesh, geometry)
	if mesh.get_polygon_count() == 0:
		push_error("敵が歩ける範囲を計算できませんでした。")
		return
	# 空の範囲を先に登録すると、後からの差し替えが経路探索に反映されないことがある。
	# そのため、計算が終わってから登録する。
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.navigation_mesh = mesh
	add_child(region)
