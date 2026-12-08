class_name Impact
extends CPUParticles3D
## 着弾点から飛び散る、四角い粒。


func start(at: Vector3, normal: Vector3, tint: Color) -> void:
	global_position = at + normal * 0.03
	direction = normal
	color = tint
	finished.connect(queue_free)
	emitting = true
