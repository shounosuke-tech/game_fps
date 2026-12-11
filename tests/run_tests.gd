extends SceneTree
## 実際の部屋とプレイヤーを使った移動のテスト。失敗があれば終了コード1を返す。

var _player: Player
var _failures: int = 0
const TEST_SETTINGS_PATH: String = "user://test_settings.cfg"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# 本物の設定ファイルを書き換えないよう、テスト用の保存先を使う。
	UserSettings.path = TEST_SETTINGS_PATH
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	UserSettings.load_settings()
	root.add_child((load("res://scenes/test_room.tscn") as PackedScene).instantiate())
	_player = (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	root.add_child(_player)
	for ticks: int in [30, 60, 144]:
		Engine.physics_ticks_per_second = ticks
		print("--- 物理更新 %d 回/秒" % ticks)
		await _test_speed_and_stop()
		await _test_jump_height()
		await _test_platform()
		await _test_ramp()
		await _test_wall_slide()
		await _test_stairs()
		await _test_stairs_varied()
		await _test_high_step()
		await _test_crouch()
		await _test_air_strafe()
		await _test_slide()
		await _test_speed_limit()
		await _test_mantle()
		await _test_wall_climb()
		await _test_wall_jump()
		await _test_momentum()
	_test_pitch()
	await _test_wheel_forward()
	Engine.physics_ticks_per_second = 60
	print("--- 射撃")
	_test_weapon_state()
	_test_loadout()
	_test_ballistics()
	_test_weapon_state_versus()
	await _test_shooting()
	await _test_ads()
	print("--- 敵")
	_test_enemy_brain()
	await _test_headshot()
	await _test_enemy()
	await _test_melee_enemy()
	await _test_enemy_model()
	await _test_pickups()
	await _test_skills()
	print("--- 対戦")
	_test_versus_rules()
	_test_music_mood()
	_test_backdrop_neon()
	_test_health_regen()
	_test_bot_brain()
	_test_net_parts()
	await _test_versus_combat()
	await _test_weapons_in_hand()
	_test_heat_state()
	_test_bounce_trace()
	await _test_future_guns()
	_test_spin_state()
	_test_map_layout()
	await _test_recoil()
	await _test_bounce_self()
	await _test_minimap()
	await _test_spin_sound()
	_test_ability_state()
	await _test_abilities()
	await _test_gun_view()
	_test_body_pose()
	await _test_versus_model()
	await _test_characters()
	# 音の再生中に終了するとエラーになるため、片付けて音声処理を待つ。
	_player.queue_free()
	for child: Node in root.get_children():
		if child.name == "TestRoom":
			child.queue_free()
	await _seconds(0.1)
	print("--- 設定")
	_test_user_settings()
	print("--- ステージの流れ")
	await _test_stage_flow()
	await _seconds(0.1)
	print("--- ステージ1を通しで進む")
	await _test_stage_01()
	print("--- 対戦の試合")
	await _test_versus_match()
	print("--- 通信")
	await _test_net_session()
	await _test_net_match()
	await _test_net_steam_missing()
	await _test_versus_maps()
	# 音楽を止めてから終わる (再生中に終了すると、使用中の物が残る)。
	for node: Node in root.find_children("*", "Node", true, false):
		if node is MusicPlayer:
			(node as MusicPlayer).stop()
	await _seconds(0.3)
	for i: int in 5:
		await process_frame
		OS.delay_msec(50)
	DirAccess.remove_absolute(TEST_SETTINGS_PATH)
	print("失敗: %d 件" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(label: String, ok: bool, value: Variant) -> void:
	print("%s %s (%s)" % ["OK  " if ok else "FAIL", label, value])
	if not ok:
		_failures += 1


func _seconds(duration: float) -> void:
	for i: int in ceili(duration * Engine.physics_ticks_per_second):
		await physics_frame


func _place(position: Vector3, yaw: float = 0.0) -> void:
	for action: String in ["move_forward", "move_back", "move_left", "move_right", "jump", "sprint", "crouch", "aim"]:
		Input.action_release(action)
	_player.global_position = position
	_player.velocity = Vector3.ZERO
	_player.yaw = yaw
	_player.reset_physics_interpolation()
	await _seconds(0.5)


## テスト用の部屋から離れた場所に、一時的な箱を置く。
const FAR: Vector3 = Vector3(200, 0, 0)


func _spawn_box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = FAR + center
	root.add_child(body)
	return body


## 高さ height の壁へ向かい、壁の手前 gap (m) でジャンプする。登り切れたら true を返す。
func _jump_at_wall(height: float, sprint: bool, hold_jump: bool, gap: float = 1.0) -> bool:
	# 登った後も前へ進み続けるので、奥行きのある台にする。
	var floor_box: StaticBody3D = _spawn_box(Vector3(0, -0.25, 0), Vector3(40, 0.5, 40))
	var wall: StaticBody3D = _spawn_box(Vector3(0, height * 0.5, -9), Vector3(4, height, 10))
	await _place(FAR + Vector3(0, 0.05, 3))
	Input.action_press("move_forward")
	if sprint:
		Input.action_press("sprint")
	var face: float = FAR.z - 4.0
	for i: int in 3 * Engine.physics_ticks_per_second:
		if _player.global_position.z - 0.35 - face <= gap:
			break
		await physics_frame
	Input.action_press("jump")
	if not hold_jump:
		await physics_frame
		await physics_frame
		Input.action_release("jump")
	await _seconds(1.5)
	var on_top: bool = _player.is_on_floor() and absf(_player.global_position.y - height) < 0.1 and _player.global_position.z < face
	for action: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(action)
	floor_box.queue_free()
	wall.queue_free()
	await _seconds(0.1)
	return on_top


func _test_mantle() -> void:
	var reach: float = _player.settings.jump_height + _player.settings.mantle_reach
	_check("跳んで縁に手が届けば、よじ登れる (高さ %.1f m)" % (reach - 0.2), await _jump_at_wall(reach - 0.2, false, false), _player.global_position)
	_check("手が届かない高さ (%.1f m) には登れない" % (reach + 0.3), not await _jump_at_wall(reach + 0.3, false, false), _player.global_position)


func _test_wall_climb() -> void:
	var height: float = 2.7
	_check("走ってジャンプを押し続けると、壁を駆け上がってよじ登れる (%.1f m)" % height, await _jump_at_wall(height, true, true), _player.global_position)
	_check("歩きでは壁を駆け上がれない", not await _jump_at_wall(height, false, true, 0.5), _player.global_position)


## 空中で壁の近くにいる状態を作り、ジャンプを押す。押す直前と直後の速度を返す。
func _kick_off_wall() -> Array[Vector3]:
	var floor_box: StaticBody3D = _spawn_box(Vector3(0, -0.25, 0), Vector3(20, 0.5, 20))
	var wall: StaticBody3D = _spawn_box(Vector3(-1.25, 3, 0), Vector3(0.5, 6, 6))
	await _place(FAR + Vector3(-0.4, 0.05, 0))
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	await _seconds(0.15)
	var before: Vector3 = _player.velocity
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	var kick: Vector3 = _player.velocity
	Input.action_release("jump")
	await _seconds(1.0)
	floor_box.queue_free()
	wall.queue_free()
	await _seconds(0.1)
	return [before, kick]


## 部屋6の縦穴と同じ形 (幅 1.9 m の壁の間、奥に高さ 3.4 m の台) で、台へ進みながら、頂点の近くでジャンプを押す。
## 台の上に立てたら true を返す。
func _climb_shaft() -> bool:
	var floor_box: StaticBody3D = _spawn_box(Vector3(0, -0.25, 0), Vector3(20, 0.5, 20))
	var west: StaticBody3D = _spawn_box(Vector3(-1.2, 3.5, -2), Vector3(0.5, 7, 12))
	var flat: StaticBody3D = _spawn_box(Vector3(1.05, 2, 0), Vector3(0.2, 4, 4))
	var block: StaticBody3D = _spawn_box(Vector3(0.3, 1.7, -4.25), Vector3(2.5, 3.4, 4.5))
	await _place(FAR + Vector3(-0.4, 0.05, 1.0))
	var jumps: int = 0
	for i: int in 5 * Engine.physics_ticks_per_second:
		var height: float = _player.global_position.y
		if height > 3.3 and _player.is_on_floor():
			break
		# 頂点の近くで、次のジャンプを押す。台に届く高さまで来たら、もう跳ばない。
		if jumps < 8 and height < 2.9 and (_player.is_on_floor() or _player.velocity.y < 1.0) and not Input.is_action_pressed("jump"):
			Input.action_press("jump")
			jumps += 1
		elif Input.is_action_pressed("jump"):
			Input.action_release("jump")
		Input.action_press("move_forward")
		await physics_frame
	for action: String in ["move_forward", "jump"]:
		Input.action_release(action)
	# 落ち着いてから、台の上に立っているかを見る。
	await _seconds(0.5)
	var on_top: bool = _player.is_on_floor() and absf(_player.global_position.y - 3.4) < 0.05 and _player.global_position.z < FAR.z - 1.7
	for body: StaticBody3D in [floor_box, west, flat, block]:
		body.queue_free()
	await _seconds(0.1)
	return on_top


func _test_wall_jump() -> void:
	var kick: Vector3 = (await _kick_off_wall())[1]
	var push: float = _player.settings.wall_jump_push_speed
	_check("壁ジャンプ (標準): 空中で壁の近くで跳ぶと、壁から離れて上へ跳ぶ", kick.x > push * 0.9 and kick.y > 3.0, kick)
	_check("壁ジャンプで、部屋6の縦穴から台に上がれる", await _climb_shaft(), _player.global_position)
	_check("壁登りだけでは、部屋6の台 (3.4 m) には上がれない", not await _jump_at_wall(3.4, true, true), _player.global_position)
	var along: Vector3 = PlayerMotion.wall_jump_velocity(Vector3(-3, 0, -2), Vector3(1, 0, 0), push)
	_check("壁ジャンプは、壁へ向かう勢いを消し、壁に沿う勢いは残す", along.is_equal_approx(Vector3(push, 0, -2)), along)


## 走るより速い勢い (スライディングや壁ジャンプでつけたもの) の扱いと、タップストレイフ。
func _test_momentum() -> void:
	var run: float = _player.settings.sprint_speed
	var floor_box: StaticBody3D = _spawn_box(Vector3(0, -0.25, 0), Vector3(80, 0.5, 80))
	# 地上で走るより速いと、勢いはゆっくり落ちる。
	await _place(FAR + Vector3(0, 0.05, 30))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	_player.velocity = Vector3(0, 0, -10)
	await _seconds(0.25)
	var early: float = _speed()
	await _seconds(1.0)
	_check("走るより速い勢いは、地上でゆっくり落ちる", early > 7.5 and early < 9.5 and absf(_speed() - run) < 0.05, [early, _speed()])

	# 着地の直前にジャンプを押せば、勢いを落とさずに跳び続けられる。
	await _place(FAR + Vector3(0, 0.05, 30))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	_player.velocity = Vector3(0, 0, -10)
	var hops: int = 0
	var was_rising: bool = false
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	for i: int in 4 * Engine.physics_ticks_per_second:
		var height: float = _player.global_position.y - FAR.y
		if _player.velocity.y > 0.0:
			was_rising = true
		elif was_rising and height < 0.25 and hops < 3:
			was_rising = false
			hops += 1
			Input.action_press("jump")
			await physics_frame
			Input.action_release("jump")
			continue
		if hops == 3 and was_rising:
			break
		await physics_frame
	_check("着地の直前に押したジャンプで、勢いを落とさず3回跳び続けられる", hops == 3 and _speed() > 9.5, [hops, _speed()])
	for action: String in ["move_forward", "sprint"]:
		Input.action_release(action)
	await _seconds(1.0)

	# 空中で移動キーを押した瞬間、勢いの向きを曲げる。回数には限りがある。
	var turn: float = _player.settings.tap_strafe_turn
	await _place(FAR + Vector3(0, 0.05, 0))
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _seconds(0.1)
	_player.velocity = Vector3(0, _player.velocity.y, -8)
	var turns: Array[float] = []
	var speeds: Array[float] = []
	for key: String in ["move_right", "move_left", "move_right", "move_left"]:
		var before: Vector3 = Vector3(_player.velocity.x, 0, _player.velocity.z)
		Input.action_press(key)
		await physics_frame
		Input.action_release(key)
		var after: Vector3 = Vector3(_player.velocity.x, 0, _player.velocity.z)
		turns.append(rad_to_deg(absf(before.signed_angle_to(after, Vector3.UP))))
		speeds.append(after.length() / before.length())
		await physics_frame
	_check("空中で横キーを押した瞬間、勢いの向きが大きく曲がり、速さはほぼ残る", not _player.is_on_floor() and absf(turns[0] - turn) < 6.0 and absf(speeds[0] - _player.settings.tap_strafe_speed_keep) < 0.03, [turns, speeds])
	_check("タップストレイフは1回の空中で決まった回数まで", turns[1] > turn - 6.0 and turns[2] > turn - 6.0 and turns[3] < 10.0, turns)
	await _seconds(1.0)
	floor_box.queue_free()
	await _seconds(0.1)


func _test_skills() -> void:
	var skill_settings: SkillSettings = _player.skill_settings
	_check("弱点ダメージ増加は、弱点の倍率に重ねて掛ける", is_equal_approx(Skill.weak_point_multiplier(1.5, Skill.Id.WEAK_POINT, skill_settings), 1.5 * skill_settings.weak_point_bonus) and is_equal_approx(Skill.weak_point_multiplier(1.5, Skill.Id.NONE, skill_settings), 1.5), Skill.weak_point_multiplier(1.5, Skill.Id.WEAK_POINT, skill_settings))
	_check("倒すと回復は、持っているときだけ", Skill.kill_heal(Skill.Id.KILL_HEAL, skill_settings) == skill_settings.kill_heal and Skill.kill_heal(Skill.Id.NONE, skill_settings) == 0, "")

	var weapon: Weapon = _player.get_node("Camera/Weapon") as Weapon
	await _place(Vector3(0, 0.05, 6))
	var enemy: Enemy = _spawn_enemy(Vector3(0, 0, 2))
	enemy.set_physics_process(false)
	_player.skill = Skill.Id.WEAK_POINT
	weapon.state.ammo = weapon.settings.magazine_size
	_player.pitch = atan2(1.7 - 1.6, 4.0)
	await _seconds(0.6)
	_click()
	await _seconds(0.2)
	var expected: int = roundi(weapon.settings.damage * weapon.settings.weak_point_multiplier * skill_settings.weak_point_bonus)
	var dealt: int = enemy.settings.max_health - enemy.health
	_check("弱点ダメージ増加を持つと、頭への威力が上がる", dealt == expected, [dealt, expected])

	_player.skill = Skill.Id.KILL_HEAL
	_player.health = 50
	enemy.health = 1
	_player.pitch = atan2(0.8 - 1.6, 4.0)
	await _seconds(0.6)
	_click()
	await _seconds(0.2)
	_check("倒すと回復を持つと、敵を倒したときに回復する", enemy.health == 0 and _player.health == 50 + skill_settings.kill_heal, _player.health)
	_player.skill = Skill.Id.NONE
	_player.health = _player.settings.max_health
	_player.pitch = 0.0
	await _clear_enemy(enemy)


func _test_ads() -> void:
	var weapon: Weapon = _player.get_node("Camera/Weapon") as Weapon
	var camera: Camera3D = _player.get_node("Camera") as Camera3D
	var gun: Node2D = weapon.get_node("View/Gun") as Node2D
	await _place(Vector3(0, 0.05, 6))
	var base_fov: float = camera.fov
	var gun_y: float = gun.position.y
	var yaw: float = _player.yaw
	_player.look(Vector2(100, 0))
	var normal_turn: float = absf(angle_difference(yaw, _player.yaw))
	var normal_recoil: float = await _recoil_of_one_shot(weapon)
	Input.action_press("aim")
	await _seconds(0.3)
	var zoom: float = weapon.settings.ads_zoom
	var expected_fov: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) * 0.5) / zoom))
	_check("右クリックの間は拡大する", absf(camera.fov - expected_fov) < 0.5, [camera.fov, expected_fov])
	var ads_sprite: Sprite2D = weapon.get_node("View/Gun/AdsSprite") as Sprite2D
	_check("のぞき込むと、照準器を構えた絵になる", ads_sprite.visible and not (weapon.get_node("View/Gun/Sprite") as Sprite2D).visible, ads_sprite.visible)
	yaw = _player.yaw
	_player.look(Vector2(100, 0))
	var aim_turn: float = absf(angle_difference(yaw, _player.yaw))
	_check("のぞき込むと、拡大した分だけ視点の回りが遅い", absf(aim_turn * zoom - normal_turn) < 0.001, [normal_turn, aim_turn])
	var aim_recoil: float = await _recoil_of_one_shot(weapon)
	_check("のぞき込むと反動が小さい", absf(aim_recoil / normal_recoil - weapon.settings.ads_recoil_multiplier) < 0.1, [normal_recoil, aim_recoil])
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _seconds(0.5)
	_check("のぞき込むと走れない", absf(_speed() - _player.settings.aim_speed) < 0.05, _speed())
	Input.action_press("crouch")
	await _seconds(0.2)
	_check("のぞき込むと滑れない", not _player.is_sliding, _player.is_sliding)
	Input.action_release("crouch")
	Input.action_release("aim")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _seconds(0.3)
	_check("右クリックを離すと元に戻る", is_equal_approx(camera.fov, base_fov) and is_equal_approx(gun.position.y, gun_y), camera.fov)
	weapon.state = WeaponState.new(weapon.settings)
	await _seconds(0.5)


## 1発撃ち、跳ね上がった視点の大きさを返す。
func _recoil_of_one_shot(weapon: Weapon) -> float:
	await _seconds(0.6)
	_click()
	var peak: float = 0.0
	for i: int in 6:
		await physics_frame
		peak = maxf(peak, float(_player.get("_recoil")))
	return peak

func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


func _test_speed_and_stop() -> void:
	await _place(Vector3(0, 0.05, 6))
	Input.action_press("move_forward")
	await _seconds(0.4)
	_check("歩きの速さが設定どおり", absf(_speed() - _player.settings.walk_speed) < 0.05, _speed())
	Input.action_press("move_right")
	await _seconds(0.3)
	_check("斜めも同じ速さ", absf(_speed() - _player.settings.walk_speed) < 0.05, _speed())
	Input.action_release("move_right")
	Input.action_press("sprint")
	await _seconds(0.3)
	_check("走りの速さが設定どおり", absf(_speed() - _player.settings.sprint_speed) < 0.05, _speed())
	Input.action_release("move_forward")
	await physics_frame
	var elapsed: float = 0.0
	while _speed() > 0.01 and elapsed < 1.0:
		await physics_frame
		elapsed += 1.0 / Engine.physics_ticks_per_second
	_check("走りから 0.1 秒以内に停止", elapsed <= 0.101, elapsed)


func _test_jump_height() -> void:
	await _place(Vector3(0, 0.05, 6))
	var start: float = _player.global_position.y
	var peak: float = start
	Input.action_press("jump")
	for i: int in Engine.physics_ticks_per_second:
		await physics_frame
		peak = maxf(peak, _player.global_position.y)
	_check("ジャンプの高さが設定どおり", absf(peak - start - _player.settings.jump_height) < 0.03, peak - start)


func _test_platform() -> void:
	await _place(Vector3(-5, 0.05, -1.3))
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _seconds(0.75)
	Input.action_release("move_forward")
	await _seconds(0.5)
	var y: float = _player.global_position.y
	_check("高さ 1 m の台に乗れる", _player.is_on_floor() and absf(y - 1.0) < 0.05, y)


func _test_ramp() -> void:
	await _place(Vector3(5.5, 1.0, -1))
	var before: Vector3 = _player.global_position
	await _seconds(2.0)
	var moved: float = before.distance_to(_player.global_position)
	_check("坂で滑らない", before.y > 0.5 and moved < 0.01, moved)
	await _place(Vector3(5.5, 0.05, 2.5))
	Input.action_press("move_forward")
	await _seconds(6.0 / _player.settings.walk_speed)
	_check("坂を歩いて上れる", _player.global_position.y > 1.45, _player.global_position.y)


func _test_wall_slide() -> void:
	await _place(Vector3(7.3, 0.05, 6.5), -PI / 4.0)
	var start_z: float = _player.global_position.z
	Input.action_press("move_forward")
	await _seconds(4.0 / _player.settings.walk_speed)
	var moved: float = start_z - _player.global_position.z
	_check("壁沿いに進む", moved > 1.5 and _player.global_position.x < 7.7, moved)
	Input.action_release("move_forward")


func _test_pitch() -> void:
	_player.look(Vector2(0, -100000))
	_check("真上を越えない", _player.pitch < PI / 2.0 and _player.pitch > 1.5, _player.pitch)
	_player.look(Vector2(0, 200000))
	_check("真下を越えない", _player.pitch > -PI / 2.0 and _player.pitch < -1.5, _player.pitch)


## 高さ 0.3 m の階段を、止まらず、浮かずに上り下りできるか。
func _test_stairs() -> void:
	for sprint: bool in [false, true]:
		var label: String = "走り" if sprint else "歩き"
		await _place(Vector3(-6, 0.05, 1.0), PI)
		if sprint:
			Input.action_press("sprint")
		Input.action_press("move_forward")
		var limit: int = 3 * Engine.physics_ticks_per_second
		var slowest: float = INF
		var airborne: int = 0
		var ticks: int = 0
		await _seconds(0.15)
		while _player.global_position.z < 5.0 and ticks < limit:
			await physics_frame
			ticks += 1
			slowest = minf(slowest, _speed())
			airborne += 0 if _player.is_on_floor() else 1
		var y: float = _player.global_position.y
		_check("%sで階段を上れる" % label, absf(y - 0.9) < 0.02, y)
		_check("%sで上る途中に減速しない" % label, slowest > _player.settings.walk_speed * 0.95, slowest)
		await _place(Vector3(-6, 0.95, 5.0), 0.0)
		if sprint:
			Input.action_press("sprint")
		Input.action_press("move_forward")
		ticks = 0
		while _player.global_position.z > 1.3 and ticks < limit:
			await physics_frame
			ticks += 1
			airborne += 0 if _player.is_on_floor() else 1
		y = _player.global_position.y
		_check("%sで階段を下りられる" % label, absf(y) < 0.02, y)
		_check("%sの上り下りで浮かない" % label, airborne == 0, airborne)


func _test_high_step() -> void:
	await _place(Vector3(-5, 0.05, -1.3))
	Input.action_press("move_forward")
	await _seconds(1.0)
	_check("1 m の台は歩いて上れない", _player.global_position.y < 0.05, _player.global_position.y)


func _test_crouch() -> void:
	await _place(Vector3(5.5, 0.05, 2.8), PI)
	Input.action_press("move_forward")
	await _seconds(1.0)
	_check("立ったままトンネルに入れない", _player.global_position.z < 3.2, _player.global_position.z)
	Input.action_press("crouch")
	Input.action_press("sprint")
	await _seconds(0.8)
	_check("しゃがみの速さが設定どおり", absf(_speed() - _player.settings.crouch_speed) < 0.05, _speed())
	Input.action_release("crouch")
	Input.action_release("sprint")
	await _seconds(0.3)
	_check("トンネル内では立ち上がらない", _player.is_crouching and _player.is_on_floor(), _player.global_position)
	await _seconds(2.5)
	_check("抜けると立ち上がる", not _player.is_crouching and _player.global_position.z > 6.8, _player.global_position)
	var camera: Camera3D = _player.get_node("Camera") as Camera3D
	await process_frame
	var eye: float = camera.global_position.y - _player.global_position.y
	_check("目の高さが 1.6 m に戻る", absf(eye - 1.6) < 0.02, eye)


## 開始位置と角度を少しずつ変え、段の角で引っかかる条件がないかを調べる。
func _test_stairs_varied() -> void:
	var failed: int = 0
	for i: int in 24:
		var angle: float = deg_to_rad(-20.0 + 40.0 * i / 23.0)
		await _place(Vector3(-6, 0.05, 1.2 + 0.007 * i), PI + angle)
		if i % 2 == 1:
			Input.action_press("sprint")
		Input.action_press("move_forward")
		var ticks: int = 0
		while _player.global_position.z < 5.0 and ticks < 3 * Engine.physics_ticks_per_second:
			await physics_frame
			ticks += 1
			var started: bool = ticks > 0.15 * Engine.physics_ticks_per_second
			if started and (not _player.is_on_floor() or _speed() < _player.settings.walk_speed * 0.95):
				failed += 1
				break
		if absf(_player.global_position.y - 0.9) > 0.02:
			failed += 1
		_player.yaw = angle
		ticks = 0
		while _player.global_position.z > 1.3 and ticks < 3 * Engine.physics_ticks_per_second:
			await physics_frame
			ticks += 1
			if not _player.is_on_floor():
				failed += 1
				break
		if absf(_player.global_position.y) > 0.02:
			failed += 1
	_check("位置と角度を変えても階段を上り下りできる", failed == 0, failed)


## 残弾、連射間隔、リロードの規則を、時間を手で進めて調べる。
func _test_weapon_state() -> void:
	var gun: WeaponSettings = WeaponSettings.new()
	var state: WeaponState = WeaponState.new(gun)
	var step: float = 1.0 / 60.0
	_check("満タンではリロードしない", not state.start_reload(), state.ammo)
	var fired: int = 0
	for i: int in 60:
		state.request_fire()
		fired += 1 if state.advance(step) == WeaponState.FireResult.FIRED else 0
	_check("連打しても毎秒4発まで", fired == 4, fired)
	state = WeaponState.new(gun)
	state.request_fire()
	fired = 0
	for i: int in 60:
		if i == 10:
			state.request_fire()
		fired += 1 if state.advance(step) == WeaponState.FireResult.FIRED else 0
	_check("少し早いクリックも発射される", fired == 2, fired)
	state.ammo = 0
	state.request_fire()
	_check("残弾0では空撃ちになる", state.advance(step) == WeaponState.FireResult.EMPTY, state.ammo)
	_check("リロードを始められる", state.start_reload(), state.reload_left)
	var elapsed: float = 0.0
	fired = 0
	while state.is_reloading() and elapsed < 5.0:
		if elapsed < 1.0:
			state.request_fire()
		fired += 1 if state.advance(step) == WeaponState.FireResult.FIRED else 0
		elapsed += step
	_check("リロード中は撃てない", fired == 0, fired)
	_check("リロードは 1.4 秒で満タン", absf(elapsed - 1.4) < 0.02 and state.ammo == 8, elapsed)
	_check("リロードした分だけ予備の弾が減る", state.reserve == gun.start_reserve - 8, state.reserve)
	state.ammo = 2
	state.reserve = 3
	state.start_reload()
	for i: int in 120:
		state.advance(step)
	_check("予備が足りなければ、ある分だけ込める", state.ammo == 5 and state.reserve == 0, [state.ammo, state.reserve])
	state.ammo = 0
	_check("予備がなければリロードできない", not state.start_reload(), state.reserve)
	var added: int = state.add_reserve(gun.max_reserve + 10)
	_check("予備は上限までしか増えない", added == gun.max_reserve and state.reserve == gun.max_reserve, state.reserve)
	_check("上限なら増えない", state.add_reserve(5) == 0, state.reserve)


## 対戦の銃の、持ち替え、拾う、入れ替えの決まり。
func _test_loadout() -> void:
	var handgun: WeaponSettings = load("res://config/weapons/handgun.tres") as WeaponSettings
	var smg: WeaponSettings = load("res://config/weapons/smg.tres") as WeaponSettings
	var rifle: WeaponSettings = load("res://config/weapons/rifle.tres") as WeaponSettings
	var loadout: Loadout = Loadout.new()
	loadout.reset(handgun, 28)
	_check("銃: 最初はハンドガンだけを手に持つ", loadout.current_settings() == handgun and loadout.slots[1] == null and loadout.current_state().reserve == 28, loadout.slots)
	_check("空の枠には持ち替えられない", not loadout.select(1) and loadout.current == 0, loadout.current)
	_check("空いた枠に拾う", loadout.take(smg, smg.start_reserve) == Loadout.TakeResult.ADDED and loadout.slots[1] == smg and loadout.states[1].ammo == smg.magazine_size, loadout.slots)
	_check("持っている銃に触れると弾が増える", loadout.take(smg, smg.start_reserve) == Loadout.TakeResult.AMMO and loadout.states[1].reserve == smg.start_reserve + smg.pickup_ammo, loadout.states[1].reserve)
	loadout.states[1].reserve = smg.max_reserve
	_check("弾が上限なら拾わない", loadout.take(smg, smg.start_reserve) == Loadout.TakeResult.NONE, loadout.states[1].reserve)
	_check("2丁持っていれば、入れ替えが要る", loadout.take(rifle, rifle.start_reserve) == Loadout.TakeResult.NEEDS_SWAP and loadout.has(rifle) < 0, loadout.slots)
	_check("しまえる", loadout.select(Loadout.HOLSTERED) and loadout.is_holstered() and loadout.current_settings() == null and loadout.hand_settings() == handgun, loadout.current)
	var dropped: WeaponSettings = loadout.swap(rifle, 5, 3)
	_check("しまっていても、最後に持っていた銃と入れ替えて手に持つ", dropped == handgun and loadout.slots[0] == rifle and loadout.current == 0 and loadout.states[0].ammo == 3 and loadout.states[0].reserve == 5, [dropped, loadout.current])
	_check("持っている銃とは入れ替えない", loadout.swap(smg, 0) == null, loadout.slots)
	loadout.select(1)
	_check("持ち替えると、最後に持っていた銃が変わる", loadout.hand == 1 and loadout.current_settings() == smg, loadout.hand)
	loadout.reset(handgun, 28)
	_check("生き返ると、拾った銃はなくなる", loadout.slots == [handgun, null] and loadout.current == 0, loadout.slots)


## 弾の散り方と、距離による威力の低下。
func _test_ballistics() -> void:
	var smg: WeaponSettings = load("res://config/weapons/smg.tres") as WeaponSettings
	var middle: float = (smg.falloff_start + smg.falloff_end) / 2.0
	_check("近くでは威力が落ちない", Ballistics.falloff(smg, smg.falloff_start) == 1.0, Ballistics.falloff(smg, smg.falloff_start))
	_check("遠いほど威力が落ちる", is_equal_approx(Ballistics.falloff(smg, middle), (1.0 + smg.falloff_min_multiplier) / 2.0) and Ballistics.falloff(smg, 999.0) == smg.falloff_min_multiplier, Ballistics.falloff(smg, middle))
	var handgun: WeaponSettings = load("res://config/weapons/handgun.tres") as WeaponSettings
	_check("対戦のハンドガンは、遠いと威力が少し落ちる", is_equal_approx(Ballistics.falloff(handgun, 90.0), handgun.falloff_min_multiplier) and handgun.falloff_min_multiplier >= 0.5, Ballistics.falloff(handgun, 90.0))
	var solo_handgun: WeaponSettings = load("res://config/weapons/handgun_solo.tres") as WeaponSettings
	_check("1人用のハンドガンは遠くても威力が落ちない", Ballistics.falloff(solo_handgun, 90.0) == 1.0, Ballistics.falloff(solo_handgun, 90.0))
	var aim: Vector3 = Vector3(0.3, -0.2, -1.0).normalized()
	_check("ばらつきが 0 なら、狙った向きへ飛ぶ", Ballistics.spread_direction(aim, 0.0, 5) == aim, "")
	var rifle_gun: WeaponSettings = load("res://config/weapons/rifle.tres") as WeaponSettings
	var hip_spreads: Array[float] = []
	for gun_name: String in ["handgun", "smg", "laser", "ricochet", "cutter"]:
		hip_spreads.append((load("res://config/weapons/%s.tres" % gun_name) as WeaponSettings).hip_spread)
	_check("腰だめでは、どの銃も弾が散り、アサルトライフルは特に広い", hip_spreads.min() >= 1.0 and rifle_gun.hip_spread > hip_spreads.max(), [hip_spreads, rifle_gun.hip_spread])
	_check("のぞき込みの途中は、散る角度が徐々に狭まる", Weapon.spread_at(rifle_gun, 0.0) == rifle_gun.hip_spread and is_equal_approx(Weapon.spread_at(rifle_gun, 0.5), (rifle_gun.hip_spread + rifle_gun.ads_spread) / 2.0) and is_equal_approx(Weapon.spread_at(rifle_gun, 1.0), rifle_gun.ads_spread), Weapon.spread_at(rifle_gun, 0.5))
	var lmg: WeaponSettings = load("res://config/weapons/lmg.tres") as WeaponSettings
	_check("軽機関銃: 弾倉が大きく、腰だめはアサルトライフルより広く散り、リロードとのぞいた時の歩きが遅い", lmg.magazine_size > rifle_gun.magazine_size and lmg.hip_spread > rifle_gun.hip_spread and lmg.reload_time > rifle_gun.reload_time and lmg.ads_move_multiplier < 1.0, [lmg.magazine_size, lmg.hip_spread])
	var cutter_gun: WeaponSettings = load("res://config/weapons/cutter.tres") as WeaponSettings
	_check("スピンカッター: 中くらいの距離まで届き、遠いほど威力が落ちる", cutter_gun.max_range >= 12.0 and Ballistics.falloff(cutter_gun, cutter_gun.max_range) < 1.0 and Ballistics.falloff(cutter_gun, 3.0) == 1.0, cutter_gun.max_range)
	var widest: float = 0.0
	var different: bool = false
	for shot: int in 200:
		var direction: Vector3 = Ballistics.spread_direction(aim, 6.0, Ballistics.seed_for(shot, 0))
		widest = maxf(widest, rad_to_deg(aim.angle_to(direction)))
		different = different or not direction.is_equal_approx(Ballistics.spread_direction(aim, 6.0, Ballistics.seed_for(shot, 1)))
	_check("弾は決めた角度の中に散る", widest <= 6.01 and widest > 4.0, widest)
	_check("粒ごとに違う向きへ散る", different, "")
	var a: Vector3 = Ballistics.spread_direction(aim, 6.0, Ballistics.seed_for(9, 2))
	_check("同じ発と粒なら、同じ向きになる (部屋と参加者で同じ)", a == Ballistics.spread_direction(aim, 6.0, Ballistics.seed_for(9, 2)), a)


## 対戦の銃の、弾の状態の決まり (連射、1発ずつ込める、空のときの追加の時間、持ち替えの待ち)。
func _test_weapon_state_versus() -> void:
	var step: float = 1.0 / 60.0
	var smg: WeaponSettings = load("res://config/weapons/smg.tres") as WeaponSettings
	var state: WeaponState = WeaponState.new(smg)
	var fired: int = 0
	for i: int in 60:
		fired += 1 if state.advance(step, true) == WeaponState.FireResult.FIRED else 0
	_check("連射の銃は、押している間撃ち続ける", absi(fired - roundi(smg.shots_per_second)) <= 1, fired)
	fired = 0
	for i: int in 30:
		fired += 1 if state.advance(step, false) == WeaponState.FireResult.FIRED else 0
	_check("離すとすぐ止まる", fired == 0, fired)
	state.ammo = 0
	var empty: int = 0
	for i: int in 30:
		empty += 1 if state.advance(step, true) == WeaponState.FireResult.EMPTY else 0
	_check("押し続けても、空撃ちの音は繰り返さない", empty == 0, empty)

	var shotgun: WeaponSettings = load("res://config/weapons/shotgun.tres") as WeaponSettings
	state = WeaponState.new(shotgun)
	state.ammo = 3
	state.start_reload()
	var elapsed: float = 0.0
	while state.ammo < 5 and elapsed < 5.0:
		state.advance(step)
		elapsed += step
	_check("ショットガンは1発ずつ込める", absf(elapsed - shotgun.reload_time * 2.0) < 0.05 and state.is_reloading(), elapsed)
	state.request_fire()
	var result: WeaponState.FireResult = WeaponState.FireResult.NONE
	for i: int in 3:
		result = state.advance(step) if result == WeaponState.FireResult.NONE else result
	_check("込めている途中でも撃てる", result == WeaponState.FireResult.FIRED and state.ammo == 4 and not state.is_reloading(), [result, state.ammo])

	var handgun: WeaponSettings = load("res://config/weapons/handgun.tres") as WeaponSettings
	state = WeaponState.new(handgun)
	state.ammo = 0
	state.start_reload()
	_check("撃ち尽くすと、リロードが長い", is_equal_approx(state.reload_left, handgun.reload_time + handgun.empty_reload_extra), state.reload_left)
	state = WeaponState.new(handgun)
	state.delay(0.3)
	elapsed = 0.0
	state.request_fire()
	while state.advance(step) != WeaponState.FireResult.FIRED and elapsed < 1.0:
		elapsed += step
		state.request_fire()
	_check("持ち替えた直後は、少し待ってから撃てる", absf(elapsed - 0.3) < 0.03, elapsed)


func _click() -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)


func _test_shooting() -> void:
	await _place(Vector3(0, 0.05, 2))
	var weapon: Weapon = _player.get_node("Camera/Weapon") as Weapon
	var camera: Camera3D = _player.get_node("Camera") as Camera3D
	var target: Target = root.find_child("Target1", true, false) as Target
	var full: int = weapon.settings.magazine_size
	_player.pitch = atan2(0.96 - 1.6, 6.0)
	await _seconds(0.1)
	var pitch_before: float = camera.global_rotation.x
	var highest: float = pitch_before
	_click()
	for i: int in 6:
		await physics_frame
		await process_frame
		highest = maxf(highest, camera.global_rotation.x)
	_check("1クリックで1発、的に当たる", weapon.state.ammo == full - 1 and target.health == 66, target.health)
	_check("反動で視点が跳ね上がる", highest > pitch_before + deg_to_rad(1.0), rad_to_deg(highest - pitch_before))
	await _seconds(0.6)
	var left: float = rad_to_deg(camera.global_rotation.x - pitch_before)
	var kept: float = weapon.settings.recoil_angle * weapon.settings.recoil_climb
	_check("視点は、戻る分だけ戻り、残りの分 (自分で戻す) だけ上がったまま", absf(left - kept) < 0.05, [left, kept])
	for i: int in 2:
		_click()
		await _seconds(0.5)
	_check("3発で倒れる", target.health == 0 and weapon.state.ammo == full - 3, target.health)
	_click()
	await _seconds(0.2)
	_check("倒れた的には当たらない", target.health == 0 and weapon.state.ammo == full - 4, weapon.state.ammo)
	await _seconds(2.0)
	_check("的が起き上がる", target.health == 100, target.health)
	_player.yaw = 0.15
	await _seconds(0.1)
	_click()
	await _seconds(0.2)
	_check("照準を外すと当たらない", target.health == 100 and weapon.state.ammo == full - 5, target.health)
	weapon.state.ammo = 1
	_click()
	await _seconds(0.5)
	_check("最後の1発を撃っただけではリロードしない", weapon.state.ammo == 0 and not weapon.state.is_reloading(), weapon.state.ammo)
	_click()
	await _seconds(0.1)
	_check("残弾0で撃つとリロードが始まる", weapon.state.is_reloading(), weapon.state.reload_left)
	await _seconds(weapon.settings.reload_time + weapon.settings.empty_reload_extra)
	_check("リロード後は満タンで、勝手に撃たない", weapon.state.ammo == weapon.settings.magazine_size, weapon.state.ammo)


func _sprint_forward(position: Vector3) -> void:
	await _place(position)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _seconds(0.3)


func _heading() -> float:
	return rad_to_deg(atan2(_player.velocity.x, -_player.velocity.z))


func _test_air_strafe() -> void:
	var run: float = _player.settings.sprint_speed
	await _sprint_forward(Vector3(0, 0.05, 6))
	Input.action_press("jump")
	await _seconds(0.1)
	Input.action_release("move_forward")
	await _seconds(0.3)
	_check("空中でキーを離しても勢いが残る", not _player.is_on_floor() and absf(_speed() - run) < 0.05, _speed())

	# 右キーを押しながら、視点を 0.5 秒で右へ 90 度回す。
	await _sprint_forward(Vector3(-3, 0.05, 6))
	Input.action_press("jump")
	await _seconds(0.05)
	Input.action_release("move_forward")
	Input.action_press("move_right")
	var ticks: int = ceili(0.5 * Engine.physics_ticks_per_second)
	for i: int in ticks:
		_player.yaw -= PI / 2.0 / ticks
		await physics_frame
	_check("視点と横キーで 60 度以上曲がれる", not _player.is_on_floor() and _heading() > 60.0, _heading())
	_check("曲がっても速さが落ちず、増えもしない", _speed() > run * 0.9 and _speed() < run + 0.05, _speed())


func _test_slide() -> void:
	var config: PlayerSettings = _player.settings
	await _place(Vector3(0, 0.05, 6))
	Input.action_press("move_forward")
	await _seconds(0.3)
	Input.action_press("crouch")
	await _seconds(0.1)
	_check("歩きからは滑らない", not _player.is_sliding and _player.is_crouching, _speed())

	await _sprint_forward(Vector3(0, 0.05, 6))
	await _seconds(config.slide_boost_cooldown)
	await _sprint_forward(Vector3(0, 0.05, 6))
	var start: Vector3 = _player.global_position
	Input.action_press("crouch")
	var fastest: float = 0.0
	var ticks: int = 0
	await physics_frame
	await physics_frame
	var started: bool = _player.is_sliding
	while _player.is_sliding and ticks < 4 * Engine.physics_ticks_per_second:
		fastest = maxf(fastest, _speed())
		await physics_frame
		ticks += 1
	var distance: float = start.distance_to(_player.global_position)
	_check("走りからしゃがむと加速して滑る", started and fastest > config.slide_speed - config.slide_deceleration * 0.1, fastest)
	_check("滑る距離は 5.5〜7 m", distance > 5.5 and distance < 7.0, distance)
	await _seconds(0.2)
	_check("滑り終わるとしゃがみ歩きになる", absf(_speed() - config.crouch_speed) < 0.05, _speed())

	await _place(Vector3(0, 0.05, 6))
	await _seconds(config.slide_boost_cooldown)
	await _sprint_forward(Vector3(0, 0.05, 6))
	Input.action_press("crouch")
	await _seconds(0.15)
	var before: float = _speed()
	Input.action_press("jump")
	await _seconds(0.3)
	_check("スライドジャンプで勢いが残る", not _player.is_on_floor() and before > config.sprint_speed and _speed() > before - config.slide_deceleration * 0.06, [before, _speed()])
	await _seconds(0.45)
	_check("しゃがんだまま着地すると滑り続ける", _player.is_sliding, _speed())


## 走る → 滑る → 連続で跳びながら曲がる、を繰り返しても、際限なく加速しないか。
func _test_speed_limit() -> void:
	var fastest: float = 0.0
	var boosts: int = 0
	var jumps: int = 0
	await _place(Vector3(0, 0.05, 4))
	await _seconds(_player.settings.slide_boost_cooldown)
	for round_index: int in 4:
		await _sprint_forward(Vector3(0, 0.05, 6))
		Input.action_press("crouch")
		await _seconds(0.1)
		boosts += 1 if _speed() > 6.0 else 0
		# しゃがみを押したまま、着地のたびに跳び、左右に曲がり続ける。
		for i: int in 2 * Engine.physics_ticks_per_second:
			var side: float = 1.0 if i < Engine.physics_ticks_per_second else -1.0
			_player.yaw -= side * 0.8 / Engine.physics_ticks_per_second
			# 押した入力は次の更新で反映されるため、空中に出てから離す。
			var was_on_floor: bool = _player.is_on_floor()
			if was_on_floor:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			await physics_frame
			jumps += 1 if was_on_floor and not _player.is_on_floor() else 0
			fastest = maxf(fastest, _speed())
	_check("加速と連続ジャンプを実際に行った", boosts == 4 and jumps >= 8 and jumps <= 16, [boosts, jumps])
	_check("繰り返しても上限を超えない", fastest < _player.settings.slide_speed + 0.05, fastest)


func _test_enemy_brain() -> void:
	var config: EnemySettings = EnemySettings.new()
	var brain: EnemyBrain = EnemyBrain.new(config)
	brain.advance(0.1, false, 5.0)
	brain.advance(0.1, true, 15.5)
	_check("見えない、または遠いと気付かない", brain.state == EnemyBrain.State.IDLE, brain.state)
	_check("見えると気付く", brain.advance(0.1, true, 14.5) == EnemyBrain.Event.NOTICED, brain.state)
	brain.advance(0.5, true, 14.0)
	brain.advance(0.1, true, 9.0)
	_check("射程外では追う", brain.state == EnemyBrain.State.CHASE, brain.state)
	brain.advance(0.1, true, 7.5, false)
	_check("弾が通らなければ撃たずに追う", brain.state == EnemyBrain.State.CHASE, brain.state)
	_check("射程内で予備動作", brain.advance(0.1, true, 7.5) == EnemyBrain.Event.WINDUP_STARTED, brain.state)
	_check("予備動作中は撃たない", brain.advance(0.4, true, 7.5) == EnemyBrain.Event.NONE, brain.state)
	_check("予備動作の後に撃つ", brain.advance(0.11, true, 7.5) == EnemyBrain.Event.FIRED, brain.state)
	brain.advance(0.9, false, 7.5)
	brain.advance(4.0, false, 7.5)
	_check("5秒たつまでは諦めない", brain.state == EnemyBrain.State.CHASE, brain.state)
	_check("5秒見えないと諦める", brain.advance(0.2, false, 7.5) == EnemyBrain.Event.LOST, brain.state)
	_check("待機中に撃たれると気付く", brain.alert() and brain.state == EnemyBrain.State.NOTICE, brain.state)


func _spawn_enemy(position: Vector3, scene: String = "res://scenes/shooter_enemy.tscn") -> Enemy:
	var enemy: Enemy = (load(scene) as PackedScene).instantiate() as Enemy
	enemy.position = position
	root.add_child(enemy)
	return enemy


## 1回の連射が全部当たったときのダメージ。
func _burst_damage(enemy: Enemy) -> int:
	var config: ShooterSettings = enemy.settings as ShooterSettings
	return config.burst_count * config.bullet_damage


func _clear_enemy(enemy: Enemy) -> void:
	enemy.queue_free()
	for bullet: Node in root.find_children("*", "EnemyBullet", true, false):
		bullet.queue_free()
	_player.health = _player.settings.max_health
	await _seconds(0.1)


func _test_enemy() -> void:
	# 壁で見えない位置。
	await _place(Vector3(-6, 0.05, -6.8))
	var enemy: Enemy = _spawn_enemy(Vector3(3, 0.05, -24))
	await _seconds(1.0)
	_check("壁越しには気付かない", enemy.brain.state == EnemyBrain.State.IDLE, enemy.brain.state)
	enemy.take_damage(1)
	var closest: float = INF
	for i: int in 12 * 60:
		await physics_frame
		closest = minf(closest, enemy.global_position.distance_to(_player.global_position))
		if enemy.brain.state == EnemyBrain.State.IDLE or _player.health < 100:
			break
	_check("撃たれると、通路を抜けて追ってくる", enemy.global_position.z > -20.0, [enemy.global_position, closest])
	await _clear_enemy(enemy)

	# 立ち止まっていると、連射が全部当たる。
	await _place(Vector3(0, 0.05, 6))
	enemy = _spawn_enemy(Vector3(0, 0.05, -1))
	while enemy.brain.state != EnemyBrain.State.RECOVER:
		await physics_frame
	await _seconds(0.9)
	_check("立ち止まっていると、連射が全部当たる", _player.health == 100 - _burst_damage(enemy), _player.health)
	await _clear_enemy(enemy)

	# 弾が出てから横へ歩くと避けられる。
	await _place(Vector3(0, 0.05, 6))
	enemy = _spawn_enemy(Vector3(0, 0.05, -1))
	while enemy.brain.state != EnemyBrain.State.RECOVER:
		await physics_frame
	await _seconds(0.2)
	Input.action_press("move_right")
	await _seconds(1.0)
	_check("撃たれて0.2秒後に横へ歩き続ければ、連射も避けられる", _player.health == 100, _player.health)
	await _clear_enemy(enemy)

	await _test_enemy_cover()

	# 弾は壁で止まる。
	await _place(Vector3(0, 0.05, 6))
	var bullet: EnemyBullet = (load("res://scenes/enemy_bullet.tscn") as PackedScene).instantiate() as EnemyBullet
	root.add_child(bullet)
	bullet.launch(Vector3(5, 1, 0), Vector3(50, 0, 0), 15)
	await _seconds(0.3)
	_check("速い弾も壁で止まる", not is_instance_valid(bullet), is_instance_valid(bullet))

	# 坂の上まで追ってくる。
	await _place(Vector3(7, 1.55, -7))
	enemy = _spawn_enemy(Vector3(5.5, 0.05, 2.5))
	var original: EnemySettings = enemy.settings
	enemy.settings = original.duplicate() as EnemySettings
	enemy.settings.attack_range = 1.0
	enemy.brain = EnemyBrain.new(enemy.settings)
	await _seconds(4.0)
	_check("坂を上って追ってくる", enemy.global_position.y > 1.4, enemy.global_position)
	await _clear_enemy(enemy)

	# 触れている間、一定の間隔でダメージを受ける。攻撃はさせない。
	await _place(Vector3(-3, 0.05, 5))
	enemy = _spawn_enemy(Vector3(-3, 0.05, 5))
	enemy.settings = original.duplicate() as EnemySettings
	# 同じ位置なので距離は 0。負の距離にして、攻撃を始めないようにする。
	enemy.settings.attack_range = -1.0
	enemy.brain = EnemyBrain.new(enemy.settings)
	var touch: int = enemy.settings.contact_damage
	await _seconds(enemy.settings.contact_interval * 0.5)
	_check("敵に触れるとダメージを受ける", _player.health == 100 - touch, _player.health)
	await _seconds(enemy.settings.contact_interval * 2.0)
	_check("触れ続けると、間隔をあけて何度も受ける", _player.health == 100 - touch * 3, _player.health)
	var touched: int = _player.health
	await _place(Vector3(-3, 0.05, 2))
	await _seconds(1.0)
	_check("離れればダメージは止まる", _player.health == touched, [_player.health, enemy.global_position.distance_to(_player.global_position)])
	await _clear_enemy(enemy)

	# 6発で倒れる。
	enemy = _spawn_enemy(Vector3(-3, 0.05, 5))
	await _seconds(0.1)
	var deaths: Array[int] = [0]
	enemy.died.connect(func() -> void: deaths[0] += 1)
	var shots: int = 0
	while enemy.health > 0:
		enemy.take_damage(34)
		shots += 1
	enemy.take_damage(34)
	_check("6発で1度だけ倒れる", shots == 6 and deaths[0] == 1, [shots, deaths[0]])
	await _seconds(1.5)
	_check("倒れた敵は消える", not is_instance_valid(enemy), is_instance_valid(enemy))

	deaths[0] = 0
	_player.died.connect(func() -> void: deaths[0] += 1)
	for i: int in 8:
		_player.take_damage(15)
	_check("体力0で1度だけ死亡になる", _player.health == 0 and deaths[0] == 1, deaths[0])



func _spawn_item(scene: String, position: Vector3) -> ItemPickup:
	var item: ItemPickup = (load(scene) as PackedScene).instantiate() as ItemPickup
	item.position = position
	root.add_child(item)
	return item


func _test_pickups() -> void:
	var weapon: Weapon = _player.get_node("Camera/Weapon") as Weapon
	var spot: Vector3 = Vector3(-3, 0.05, 5)
	await _place(spot)
	_player.health = 50
	var bottle: ItemPickup = _spawn_item("res://scenes/health_pickup.tscn", spot)
	var heal: int = bottle.settings.health_amount
	await _seconds(0.2)
	_check("回復の瓶で体力が戻る", _player.health == 50 + heal and not bottle.monitoring, _player.health)
	await _seconds(0.5)
	_check("拾った物は消える", not is_instance_valid(bottle), is_instance_valid(bottle))

	_player.health = _player.settings.max_health
	bottle = _spawn_item("res://scenes/health_pickup.tscn", spot)
	await _seconds(0.2)
	_check("体力が満タンなら拾わずに残る", is_instance_valid(bottle) and bottle.monitoring, _player.health)
	_player.health = 90
	await _seconds(0.2)
	_check("重なったまま体力が減れば、その時点で拾う", _player.health == 100 and not bottle.monitoring, _player.health)

	weapon.state.reserve = 10
	var box: ItemPickup = _spawn_item("res://scenes/ammo_pickup.tscn", spot)
	await _seconds(0.2)
	_check("弾の箱で予備の弾が増える", weapon.state.reserve == 10 + box.settings.ammo_amount, weapon.state.reserve)
	weapon.state.reserve = weapon.settings.max_reserve
	box = _spawn_item("res://scenes/ammo_pickup.tscn", spot)
	await _seconds(0.2)
	_check("予備の弾が上限なら拾わずに残る", is_instance_valid(box) and box.monitoring, weapon.state.reserve)
	box.queue_free()
	weapon.equipped = false
	weapon.state.reserve = 0
	box = _spawn_item("res://scenes/ammo_pickup.tscn", spot)
	await _seconds(0.2)
	_check("銃を持つ前は弾を拾わない", weapon.state.reserve == 0 and box.monitoring, weapon.state.reserve)
	box.queue_free()
	weapon.equipped = true
	weapon.state.reserve = weapon.settings.start_reserve

	# 倒した敵は弾を落とす。前のテストで倒した敵の落とし物は片付けておく。
	for old: Node in root.find_children("*", "ItemPickup", false, false):
		old.queue_free()
	var enemy: Enemy = _spawn_enemy(Vector3(3, 0.05, -24))
	await _seconds(0.1)
	enemy.take_damage(10000)
	await _seconds(0.1)
	var drops: Array[Node] = root.find_children("*", "ItemPickup", false, false).filter(
		func(item: Node) -> bool: return (item as ItemPickup).kind == ItemPickup.Kind.DROPPED_AMMO and not item.is_queued_for_deletion()
	)
	_check("倒した敵は弾を落とす", drops.size() == 1 and (drops[0] as Node3D).global_position.distance_to(enemy.global_position) < 0.5, [drops.size(), (drops[0] as Node3D).global_position if drops.size() > 0 else Vector3.ZERO, enemy.global_position])
	for drop: Node in drops:
		drop.queue_free()
	await _clear_enemy(enemy)


func _test_melee_enemy() -> void:
	var scene: String = "res://scenes/melee_enemy.tscn"
	_player.health = _player.settings.max_health
	# 立ち止まっていると殴られる。
	await _place(Vector3(0, 0.05, 6))
	var enemy: Enemy = _spawn_enemy(Vector3(0, 0.05, -1), scene)
	var config: MeleeSettings = enemy.settings as MeleeSettings
	var ticks: int = 0
	while enemy.brain.state != EnemyBrain.State.WINDUP and ticks < 6 * 60:
		await physics_frame
		ticks += 1
	var gap: float = enemy.global_position.distance_to(_player.global_position)
	_check("近接の敵は走って近づき、目の前で予備動作に入る", enemy.brain.state == EnemyBrain.State.WINDUP and gap <= config.attack_range, [ticks / 60.0, gap])
	_check("予備動作の間はまだ当たらない", _player.health == 100, _player.health)
	while enemy.brain.state == EnemyBrain.State.WINDUP:
		await physics_frame
	_check("立ち止まっていると殴られる", _player.health == 100 - config.strike_damage, _player.health)
	var recover_from: Vector3 = enemy.global_position
	await _seconds(config.recover_time - 0.1)
	_check("殴った後はしばらく動かない", enemy.global_position.distance_to(recover_from) < 0.3, enemy.global_position.distance_to(recover_from))
	await _clear_enemy(enemy)

	# 予備動作を見てから後ろへ下がると避けられる。人が反応するまでの時間を 0.2 秒とする。
	await _place(Vector3(0, 0.05, 6))
	enemy = _spawn_enemy(Vector3(0, 0.05, -1), scene)
	while enemy.brain.state != EnemyBrain.State.WINDUP:
		await physics_frame
	await _seconds(0.2)
	Input.action_press("move_back")
	while enemy.brain.state == EnemyBrain.State.WINDUP:
		await physics_frame
	Input.action_release("move_back")
	_check("予備動作を見て0.2秒後に下がれば避けられる", _player.health == 100, [_player.health, enemy.global_position.distance_to(_player.global_position)])
	await _clear_enemy(enemy)

	# 壁の向こうへは殴らない。
	await _place(Vector3(-6, 0.05, -6.8))
	enemy = _spawn_enemy(Vector3(3, 0.05, -24), scene)
	await _seconds(1.0)
	_check("近接の敵も壁越しには気付かない", enemy.brain.state == EnemyBrain.State.IDLE, enemy.brain.state)
	enemy.take_damage(1)
	ticks = 0
	while _player.health == 100 and ticks < 12 * 60:
		await physics_frame
		ticks += 1
	_check("撃たれると、通路を抜けて殴りに来る", _player.health == 100 - config.strike_damage, [_player.health, enemy.global_position])
	await _clear_enemy(enemy)

	# 体だけなら4発、頭だけなら3発で倒れる。
	var weapon_settings: WeaponSettings = (_player.get_node("Camera/Weapon") as Weapon).settings
	var body_shots: int = ceili(float(config.max_health) / weapon_settings.damage)
	var head_shots: int = ceili(config.max_health / (weapon_settings.damage * weapon_settings.weak_point_multiplier))
	_check("近接の敵は、体だけなら4発、頭だけなら3発", body_shots == 4 and head_shots == 3, [body_shots, head_shots])

## 高さ 1 m の台を挟んで向かい合う。
func _test_enemy_cover() -> void:
	await _place(Vector3(-5, 0.05, -1.9))
	var enemy: Enemy = _spawn_enemy(Vector3(-5, 0.05, -6.4))
	while enemy.brain.state != EnemyBrain.State.RECOVER:
		await physics_frame
	var position_at_shot: Vector3 = enemy.global_position
	await _seconds(0.75)
	_check("台越しでも、出ている上半身に当てる", _player.health == 100 - _burst_damage(enemy) and position_at_shot.z < -5.5, [_player.health, position_at_shot])
	await _clear_enemy(enemy)

	# 台の陰でしゃがむ。撃つときは必ず弾道が通っていること。
	await _place(Vector3(-5, 0.05, -1.9))
	Input.action_press("crouch")
	await _seconds(0.3)
	enemy = _spawn_enemy(Vector3(-5, 0.05, -6.4))
	await physics_frame
	enemy.brain.alert()
	var first_shot: Vector3 = Vector3.ZERO
	for i: int in 10 * 60:
		await physics_frame
		if first_shot == Vector3.ZERO and enemy.brain.state == EnemyBrain.State.RECOVER:
			first_shot = enemy.global_position
		if _player.health < 100:
			break
	_check("陰でしゃがむと、回り込んで当てる", _player.health < 100, [_player.health, first_shot])
	await _clear_enemy(enemy)

	# 予備動作の間に台の陰でしゃがむと、弾は台に当たる。
	await _place(Vector3(-5, 0.05, -1.9))
	enemy = _spawn_enemy(Vector3(-5, 0.05, -6.4))
	while enemy.brain.state != EnemyBrain.State.WINDUP:
		await physics_frame
	Input.action_press("crouch")
	while enemy.brain.state != EnemyBrain.State.RECOVER:
		await physics_frame
	await _seconds(0.7)
	_check("予備動作の間に隠れると当たらない", _player.health == 100, _player.health)
	Input.action_release("crouch")
	await _clear_enemy(enemy)


## 敵を止めて、高さを変えて撃つ。
func _test_headshot() -> void:
	var weapon: Weapon = _player.get_node("Camera/Weapon") as Weapon
	var body_damage: int = weapon.settings.damage
	var head_damage: int = roundi(body_damage * weapon.settings.weak_point_multiplier)
	var weak_hits: Array[int] = [0]
	weapon.shot_landed.connect(func(_damaged: bool, _downed: bool, weak: bool) -> void: weak_hits[0] += 1 if weak else 0)
	for distance: float in [2.0, 6.0]:
		await _place(Vector3(0, 0.05, 6))
		var enemy: Enemy = _spawn_enemy(Vector3(0, 0, 6.0 - distance))
		enemy.set_physics_process(false)
		# [狙う高さ, 期待するダメージ]
		for expected: Array in [[1.7, head_damage], [1.55, head_damage], [0.8, body_damage], [0.3, body_damage], [2.1, 0]]:
			weapon.state.ammo = weapon.settings.magazine_size
			enemy.health = enemy.settings.max_health
			_player.pitch = atan2(float(expected[0]) - 1.6, distance)
			await _seconds(0.6)
			_click()
			await _seconds(0.2)
			var dealt: int = enemy.settings.max_health - enemy.health
			_check("距離 %d m、高さ %.1f m を撃つ" % [distance, expected[0]], dealt == expected[1], dealt)
		await _clear_enemy(enemy)
	_check("弱点の命中だけを知らせる", weak_hits[0] == 4, weak_hits[0])

	await _place(Vector3(0, 0.05, 6))
	var target: Enemy = _spawn_enemy(Vector3(0, 0, 2))
	target.set_physics_process(false)
	weapon.state.ammo = weapon.settings.magazine_size
	_player.pitch = atan2(1.55 - 1.6, 4.0)
	await _seconds(0.6)
	var shots: int = 0
	while target.health > 0 and shots < 8:
		_click()
		shots += 1
		await _seconds(0.6)
	_check("頭だけなら4発で倒れる", shots == 4, shots)
	_player.pitch = 0.0
	await _seconds(1.5)


func _stage_player() -> Player:
	return current_scene.get_node("World/Player") as Player


## 再開して新しいシーンになるまでの時間を返す。
func _wait_restart(old_id: int, limit: float) -> float:
	var ticks: int = 0
	while ticks < limit * Engine.physics_ticks_per_second:
		await physics_frame
		ticks += 1
		if current_scene and current_scene.get_instance_id() != old_id:
			break
	return float(ticks) / Engine.physics_ticks_per_second


func _test_stage_flow() -> void:
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)
	change_scene_to_file("res://tests/test_main.tscn")
	await _seconds(0.5)
	var weapon: Weapon = _stage_player().get_node("Camera/Weapon") as Weapon
	var result: ResultScreen = current_scene.get_node("ResultScreen") as ResultScreen
	_check("開始時は結果画面が出ていない", not result.visible and not paused, current_scene.get("phase"))
	await _test_pause_menu()

	# 死亡 → 何もしない
	_click()
	await _seconds(0.1)
	(current_scene.get_node("World/Enemy") as Enemy).take_damage(34)
	var old_id: int = current_scene.get_instance_id()
	_stage_player().take_damage(1000)
	Input.action_press("move_forward")
	_click()
	await _seconds(0.4)
	var camera: Camera3D = _stage_player().get_node("Camera") as Camera3D
	_check("倒れると視点が下がって傾く", camera.global_position.y < 0.5 and absf(camera.global_rotation.z) > 0.5, camera.global_position.y)
	_check("倒れると動けず、撃てない", _stage_player().velocity.length() < 0.5 and weapon.state.ammo == weapon.settings.magazine_size - 1, weapon.state.ammo)
	_check("死亡の表示が出る", result.visible and (result.get_node("Title") as Label).text not in ["", "RESULT_DEATH"], (result.get_node("Title") as Label).text)
	Input.action_release("move_forward")
	var waited: float = 0.4 + await _wait_restart(old_id, 3.0)
	_check("2秒以内に自動で再開する", waited < 2.0, waited)
	await _seconds(0.2)
	weapon = _stage_player().get_node("Camera/Weapon") as Weapon
	var enemy: Enemy = current_scene.get_node("World/Enemy") as Enemy
	_check("体力、残弾、敵、時間が元に戻る", _stage_player().health == 100 and weapon.state.ammo == weapon.settings.magazine_size and enemy.health == enemy.settings.max_health and float(current_scene.get("play_time")) < 0.5, current_scene.get("play_time"))

	# 死亡 → クリック
	old_id = current_scene.get_instance_id()
	_stage_player().take_damage(1000)
	await _seconds(0.6)
	_click()
	waited = 0.6 + await _wait_restart(old_id, 3.0)
	_check("クリックですぐ再開する", waited < 1.0, waited)
	await _seconds(0.3)
	weapon = _stage_player().get_node("Camera/Weapon") as Weapon
	_check("再開のクリックで弾が出ない", weapon.state.ammo == weapon.settings.magazine_size, weapon.state.ammo)

	# 敵を倒さずに出口へ走る。敵は実際に攻撃してくる。
	# 出口の動作を見るための確認なので、途中で倒れないよう弾を弱める。
	var runner_enemy: Enemy = current_scene.get_node("World/Enemy") as Enemy
	var gentle: ShooterSettings = runner_enemy.settings.duplicate() as ShooterSettings
	gentle.bullet_damage = 1
	runner_enemy.settings = gentle
	Input.action_press("sprint")
	Input.action_press("move_forward")
	var ticks: int = 0
	result = current_scene.get_node("ResultScreen") as ResultScreen
	var hint: CanvasLayer = current_scene.get_node("HintLayer") as CanvasLayer
	while not hint.visible and ticks < 15 * 60:
		await physics_frame
		ticks += 1
	var exit: StageExit = current_scene.get_node("World/StageExit") as StageExit
	_check("敵が残っていると出口は閉じていて、案内が出る", hint.visible and not result.visible and not exit.is_open, _stage_player().global_position)
	(current_scene.get_node("World/Enemy") as Enemy).take_damage(1000)
	await _seconds(0.1)
	_check("敵を全員倒すと出口が開く", exit.is_open, exit.is_open)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var cleared_time: float = current_scene.get("play_time")
	_check("開いた出口の前にいればクリアになる", paused and _stage_player().health > 0, [(result.get_node("Title") as Label).text, (result.get_node("Detail") as Label).text, _stage_player().health])
	await _seconds(1.0)
	_check("クリア後は時間が進まない", is_equal_approx(current_scene.get("play_time"), cleared_time), cleared_time)
	old_id = current_scene.get_instance_id()
	_click()
	await _wait_restart(old_id, 2.0)
	await _seconds(0.3)
	weapon = _stage_player().get_node("Camera/Weapon") as Weapon
	_check("クリックでもう一度遊べる", current_scene.get_instance_id() != old_id and not paused and weapon.state.ammo == weapon.settings.magazine_size, paused)

	# 倒した敵は戻らない
	(current_scene.get_node("World/Enemy") as Enemy).take_damage(1000)
	await _seconds(6.0)
	_check("倒した敵は再出現しない", root.find_children("*", "Enemy", true, false).is_empty(), root.find_children("*", "Enemy", true, false).size())
	result = current_scene.get_node("ResultScreen") as ResultScreen
	_check("離れた場所で倒しただけではクリアにならない", not result.visible, result.visible)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _seconds(8.0)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_check("倒した後に出口まで走るとクリアになる", result.visible and paused, result.visible)
	paused = false
	_check("時間の表示", ResultScreen.format_time(75.46) == "1:15.4", ResultScreen.format_time(75.46))
	for locale: String in ["ja", "en"]:
		TranslationServer.set_locale(locale)
		for key: String in ["RESULT_DEATH", "RESULT_CLEAR", "RESULT_TIME", "HINT_RETRY", "HINT_AGAIN", "HINT_EXIT_CLOSED", "HINT_DOOR_ENEMIES", "HINT_DOOR_TARGETS", "HINT_JUMP", "HINT_CROUCH", "HINT_SLIDE", "HINT_SHOOT", "HINT_WEAK_POINT", "PAUSE_TITLE", "PAUSE_RESUME", "PAUSE_SETTINGS", "SETTINGS_TITLE", "SETTINGS_MOUSE", "SETTINGS_RESET", "SETTINGS_BACK", "SETTINGS_PRESS", "SETTINGS_WAITING", "SETTINGS_SWAPPED", "SETTINGS_HAND", "SETTINGS_HAND_RIGHT", "SETTINGS_HAND_LEFT", "SETTINGS_MUSIC", "SETTINGS_SFX", "MOUSE_BUTTON_1", "MOUSE_BUTTON_2", "MOUSE_BUTTON_3", "MOUSE_BUTTON_8", "MOUSE_BUTTON_9", "HINT_DOOR_SKILL", "SKILL_WEAK_POINT", "SKILL_WEAK_POINT_HINT", "SKILL_WEAK_POINT_GOT", "SKILL_KILL_HEAL", "SKILL_KILL_HEAL_HINT", "SKILL_KILL_HEAL_GOT", "TITLE_NAME", "TITLE_SINGLE", "TITLE_VERSUS", "TITLE_QUIT", "PAUSE_QUIT", "VERSUS_YOU", "VERSUS_BOT", "VERSUS_SCORE", "VERSUS_KILLED_BY", "VERSUS_DOWN", "VERSUS_RESPAWN", "VERSUS_YOU_DOWNED", "VERSUS_RESULT", "VERSUS_RANK", "VERSUS_AGAIN", "VERSUS_TO_TITLE"] + UserSettings.ACTIONS.map(func(action: StringName) -> String: return "ACTION_" + String(action).to_upper()):
			if tr(key) == key:
				_check("翻訳がある", false, [locale, key])
	current_scene.queue_free()



func _key(code: Key, pressed: bool = true) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func _press_key(code: Key) -> void:
	Input.parse_input_event(_key(code))
	Input.parse_input_event(_key(code, false))
	for i: int in 3:
		await process_frame


func _test_user_settings() -> void:
	UserSettings.reset_to_defaults()
	_check("初期設定ではジャンプは Space", InputMap.action_has_event(&"jump", _key(KEY_SPACE)), UserSettings.describe(UserSettings.event_of(&"jump")))
	_check("Esc は割り当てられず、ホイールは前進とジャンプの2つ目にしか割り当てられない", not UserSettings.can_bind(_key(KEY_ESCAPE)) and not UserSettings.can_bind(_mouse(MOUSE_BUTTON_WHEEL_UP)), "")
	var swapped: StringName = UserSettings.bind(&"jump", _key(KEY_K))
	_check("ジャンプを K に変えられる", swapped == &"" and InputMap.action_has_event(&"jump", _key(KEY_K)) and not InputMap.action_has_event(&"jump", _key(KEY_SPACE)), UserSettings.describe(UserSettings.event_of(&"jump")))
	swapped = UserSettings.bind(&"jump", _key(KEY_W))
	_check("使用中のキーを選ぶと入れ替わる", swapped == &"move_forward" and InputMap.action_has_event(&"jump", _key(KEY_W)) and InputMap.action_has_event(&"move_forward", _key(KEY_K)), swapped)
	UserSettings.bind(&"reload", _mouse(MOUSE_BUTTON_RIGHT))
	_check("マウスボタンも割り当てられる", InputMap.action_has_event(&"reload", _mouse(MOUSE_BUTTON_RIGHT)), UserSettings.describe(UserSettings.event_of(&"reload")))
	UserSettings.set_mouse_scale(5.0)
	_check("マウス感度の倍率は上限で止まる", is_equal_approx(UserSettings.mouse_scale, UserSettings.MOUSE_SCALE_MAX), UserSettings.mouse_scale)
	UserSettings.set_mouse_scale(1.5)
	UserSettings.set_ads_mouse_scale(0.5)
	var normal_factor: float = Player.mouse_factor(0.0, 3.0)
	var ads_factor: float = Player.mouse_factor(1.0, 3.0)
	_check("のぞき込み中の感度は、のぞき込んでいる間だけ普段の感度に重なる", is_equal_approx(normal_factor, 1.5) and is_equal_approx(ads_factor, 1.5 * 0.5 / 3.0), [normal_factor, ads_factor])
	UserSettings.set_left_handed(true)
	# 保存した設定を、起動し直したつもりで読み直す。
	UserSettings.load_settings()
	_check("割り当てとマウス感度は保存され、次の起動でも残る", InputMap.action_has_event(&"jump", _key(KEY_W)) and InputMap.action_has_event(&"move_forward", _key(KEY_K)) and InputMap.action_has_event(&"reload", _mouse(MOUSE_BUTTON_RIGHT)) and is_equal_approx(UserSettings.mouse_scale, 1.5) and is_equal_approx(UserSettings.ads_mouse_scale, 0.5) and UserSettings.left_handed, [UserSettings.key_names(), UserSettings.mouse_scale, UserSettings.ads_mouse_scale])
	var player_settings: PlayerSettings = load("res://config/player_settings.tres") as PlayerSettings
	_check("設定ファイルの基本値は書き換えない", is_equal_approx(player_settings.mouse_sensitivity, 0.1), player_settings.mouse_sensitivity)
	# 音量: 保存され、音の通り道 (バス) に反映される。0 なら消える。
	UserSettings.set_music_volume(0.3)
	UserSettings.set_sfx_volume(0.0)
	UserSettings.load_settings()
	var music_bus: int = AudioServer.get_bus_index(UserSettings.MUSIC_BUS)
	var sfx_bus: int = AudioServer.get_bus_index(UserSettings.SFX_BUS)
	_check("音楽と効果音の音量は保存され、それぞれの通り道に反映される", is_equal_approx(UserSettings.music_volume, 0.3) and UserSettings.sfx_volume == 0.0 and music_bus > 0 and sfx_bus > 0 and is_equal_approx(AudioServer.get_bus_volume_db(music_bus), linear_to_db(0.3)) and AudioServer.is_bus_mute(sfx_bus), [UserSettings.music_volume, UserSettings.sfx_volume])
	UserSettings.reset_to_defaults()
	_check("初期設定に戻せる", InputMap.action_has_event(&"jump", _key(KEY_SPACE)) and InputMap.action_has_event(&"move_forward", _key(KEY_W)) and is_equal_approx(UserSettings.mouse_scale, 1.0) and is_equal_approx(UserSettings.ads_mouse_scale, 1.0) and not UserSettings.left_handed, UserSettings.key_names())
	_check("初期設定に戻すと、音量も元に戻る", UserSettings.music_volume == 1.0 and UserSettings.sfx_volume == 1.0 and not AudioServer.is_bus_mute(AudioServer.get_bus_index(UserSettings.SFX_BUS)), [UserSettings.music_volume, UserSettings.sfx_volume])
	_test_sound_buses()


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return event


## 一時停止メニューからキーを変え、Esc で戻る。
func _test_pause_menu() -> void:
	var menu: PauseMenu = current_scene.get_node("PauseMenu") as PauseMenu
	await _press_key(KEY_ESCAPE)
	_check("Esc で一時停止し、メニューが出る", paused and menu.visible, paused)
	menu.show_keys_page()
	menu.start_waiting(&"jump")
	await _press_key(KEY_J)
	_check("メニューで押したキーがジャンプに割り当たる", InputMap.action_has_event(&"jump", _key(KEY_J)) and menu.waiting_action == &"", UserSettings.key_names())
	menu.start_waiting(&"crouch")
	await _press_key(KEY_ESCAPE)
	_check("割り当て待ちの Esc は取り消しになる", menu.waiting_action == &"" and menu.is_on_keys_page() and paused and InputMap.action_has_event(&"crouch", _key(KEY_CTRL)), UserSettings.key_names())
	await _press_key(KEY_ESCAPE)
	_check("キー設定で Esc を押すと、メニューの最初に戻る", not menu.is_on_keys_page() and paused, paused)
	await _press_key(KEY_ESCAPE)
	_check("もう一度 Esc で再開する", not paused and not menu.visible, paused)
	UserSettings.reset_to_defaults()

## 走って目的地へ向かう。着いたら true を返す。
func _walk_to(x: float, z: float, limit: float = 8.0) -> bool:
	var player: Player = _stage_player()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var arrived: bool = false
	for i: int in int(limit * Engine.physics_ticks_per_second):
		var offset: Vector2 = Vector2(x - player.global_position.x, z - player.global_position.z)
		if offset.length() < 0.4:
			arrived = true
			break
		player.yaw = atan2(-offset.x, -offset.y)
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("sprint")
	return arrived


func _defeat(room: Node) -> void:
	for node: Node in room.get_children():
		if node is Enemy:
			(node as Enemy).take_damage(10000)
	await _seconds(0.1)


func _test_stage_01() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _seconds(0.5)
	var stage: Node = current_scene.get_node("World/Stage")
	var player: Player = _stage_player()
	var hint: Label = current_scene.get_node("HintLayer/Label") as Label
	var enemies: Array[Node] = get_nodes_in_group("enemies")
	_check("敵は9体", enemies.size() == 9, enemies.size())
	for node: Node in enemies:
		var enemy: Enemy = node as Enemy
		if not enemy.is_on_floor() or enemy.brain.state != EnemyBrain.State.IDLE:
			_check("敵が床に立って待機している", false, enemy.get_path())
	_click()
	await _seconds(0.1)
	_check("銃を拾うまで撃てない", player.weapon.state.ammo == player.weapon.settings.magazine_size and not player.weapon.equipped, player.weapon.state.ammo)

	# 部屋1: 立ったままでは通れず、動作を使えば通れる。
	_check("跳ばないと段を越えられない", not await _walk_to(0, -1, 2.0), player.global_position)
	_check("ジャンプの案内が出て、キー名が入る", current_scene.get("hint_key") == "HINT_JUMP" and hint.text == tr("HINT_JUMP").format({"jump": "Space"}), hint.text)
	Input.action_press("jump")
	await _seconds(0.05)
	var passed: bool = await _walk_to(0, -2.5, 3.0)
	Input.action_release("jump")
	_check("跳ぶと越えられる", passed, player.global_position)
	_check("立ったままでは梁をくぐれない", not await _walk_to(0, -7, 2.0), player.global_position)
	Input.action_press("crouch")
	passed = await _walk_to(0, -7, 6.0)
	Input.action_release("crouch")
	_check("しゃがむとくぐれる", passed, player.global_position)
	await _seconds(0.3)
	await _walk_to(0, -10.2)
	Input.action_press("crouch")
	passed = await _walk_to(0, -19, 8.0)
	Input.action_release("crouch")
	_check("トンネルを抜けられる", passed, player.global_position)

	# 部屋2
	_check("銃の場所に着く", await _walk_to(0, -25.9), player.global_position)
	await _seconds(0.1)
	_check("銃を拾える", player.weapon.equipped, player.weapon.equipped)
	await _walk_to(1.8, -26)
	# 弾の箱は射的のカウンターの奥にあるので、カウンターの間を通って回り込む。
	await _walk_to(0, -32.8)
	_check("弾の箱を拾うと予備の弾が増える", await _walk_to(5, -33) and player.weapon.state.reserve == player.weapon.settings.start_reserve + (stage.get_node("Room2Range/Ammo1") as ItemPickup).settings.ammo_amount, player.weapon.state.reserve)
	var reserve_at_door: int = player.weapon.state.reserve
	await _walk_to(0, -35)
	_check("的を倒すまで扉は通れない", not await _walk_to(0, -41, 2.0) and current_scene.get("hint_key") == "HINT_DOOR_TARGETS", player.global_position)
	var storage: Node = stage.get_node("Room2Range")
	for target: String in ["Target1", "Target2", "Target2"]:
		(storage.get_node(target) as Target).take_damage(1000)
	_check("的が残っていると開かない", not (storage.get_node("Door") as StageDoor).is_open, "")
	(storage.get_node("Target3") as Target).take_damage(1000)
	await _seconds(0.1)
	_check("的を全部倒すと通れる", await _walk_to(0, -46), player.global_position)

	# 部屋3
	player.health = 40
	await _defeat(stage.get_node("Room3GuardPost"))
	_check("扉が開いても体力は回復しない", player.health == 40, player.health)

	# 倒れると、最後に開けた扉の先から再開する。
	await _seconds(0.5)
	var old_id: int = current_scene.get_instance_id()
	var died_time: float = current_scene.get("play_time")
	player.take_damage(1000)
	await _seconds(0.6)
	_click()
	await _wait_restart(old_id, 3.0)
	await _seconds(0.3)
	stage = current_scene.get_node("World/Stage")
	player = _stage_player()
	hint = current_scene.get_node("HintLayer/Label") as Label
	var facing: Vector2 = Vector2(-sin(player.yaw), -cos(player.yaw))
	_check("最後に開けた扉の先 (部屋4への通路) から、先を向いて再開する", Vector2(player.global_position.x - 9.25, player.global_position.z + 54.5).length() < 0.5 and facing.x > 0.99, [player.global_position, facing])
	_check("再開しても銃を持っている", player.weapon.equipped and player.weapon.state.ammo == player.weapon.settings.magazine_size, player.weapon.equipped)
	_check("再開すると体力は満タン、予備の弾は扉を開けた時点の数", player.health == 100 and player.weapon.state.reserve == reserve_at_door, [player.health, player.weapon.state.reserve, reserve_at_door])
	_check("再開しても、拾った物は戻らない", not stage.get_node("Room2Range").has_node("Ammo1") and stage.get_node("Room3GuardPost").has_node("Ammo1"), "")
	_check("開けた扉は開いたまま", (stage.get_node("Room2Range/Door") as StageDoor).is_open and (stage.get_node("Room3GuardPost/Door") as StageDoor).is_open, "")
	_check("倒した的と敵は戻らず、先の敵は残る", not stage.get_node("Room2Range").has_node("Target1") and not stage.get_node("Room3GuardPost").has_node("Enemy1") and get_nodes_in_group("enemies").size() == 8, get_nodes_in_group("enemies").size())
	var resumed_time: float = current_scene.get("play_time")
	_check("時間は倒れた時点から続く", resumed_time >= died_time and resumed_time < died_time + 1.5, [died_time, resumed_time])
	_check("部屋4に着く", await _walk_to(17, -54.5), player.global_position)

	# 部屋4: 敵が実際に気付いて攻撃してくるかも見る。
	var plaza: Node = stage.get_node("Room4Plaza")
	await _walk_to(22, -50)
	for i: int in 15 * 60:
		await physics_frame
		if player.health < 100:
			break
	_check("部屋4の敵が攻撃してくる", player.health < 100, player.health)
	_check("敵が気付くと、戦闘の曲に変わる", (current_scene.get_node("Music") as MusicPlayer).mood.combat, "")
	await _defeat(plaza)
	await _walk_to(27.5, -48.2)
	await _walk_to(34, -54.5)
	_check("部屋5に着く", await _walk_to(43, -54.5), player.global_position)

	# 部屋5: スキルを選ぶまで、部屋6への扉は開かない。
	await _walk_to(50.5, -54.5)
	await _walk_to(50.5, -71.2)
	var skill_door: StageDoor = stage.get_node("Room6Club/Door") as StageDoor
	_check("スキルを選ぶまで、部屋6への扉は閉じている", not skill_door.is_open and hint.text == tr("HINT_DOOR_SKILL"), hint.text)
	await _walk_to(50.5, -54.5)
	await _walk_to(43.5, -54.4)
	await _seconds(0.6)
	_check("台に近づくと、スキルの説明と選ぶキーが出る", hint.text.begins_with(tr("SKILL_WEAK_POINT")) and hint.text.contains("F"), hint.text)
	await _press_key(KEY_F)
	await _seconds(0.1)
	var choice: Node = stage.get_node("Room5ServerHall/SkillChoice")
	_check("調べるキーでスキルを選び、台はすべて消える", player.skill == Skill.Id.WEAK_POINT and (choice as SkillChoice).altars().is_empty(), [player.skill, (choice as SkillChoice).altars().size()])
	_check("選んだスキルを知らせる", hint.text == tr("SKILL_WEAK_POINT_GOT"), hint.text)
	_check("スキルを選ぶと、部屋6への扉が開く", skill_door.is_open, "")
	await _press_key(KEY_F)
	_check("選び直すことはできない", player.skill == Skill.Id.WEAK_POINT, player.skill)
	await _walk_to(50.5, -54.5)
	_check("部屋6に着く", await _walk_to(50.5, -74), player.global_position)

	# 部屋6で倒れても、選んだスキルは残り、部屋6の入口から再開する。
	await _seconds(0.3)
	old_id = current_scene.get_instance_id()
	player.take_damage(1000)
	await _seconds(0.6)
	_click()
	await _wait_restart(old_id, 3.0)
	await _seconds(0.3)
	stage = current_scene.get_node("World/Stage")
	player = _stage_player()
	hint = current_scene.get_node("HintLayer/Label") as Label
	_check("部屋6で倒れると、部屋6の入口から再開する", Vector2(player.global_position.x - 50.5, player.global_position.z + 73.75).length() < 0.5, player.global_position)
	_check("再開しても、選んだスキルは残る", player.skill == Skill.Id.WEAK_POINT and not stage.get_node("Room5ServerHall").has_node("SkillChoice"), player.skill)

	# 部屋6: 敵が坂を使って舞台から下りてこられるか。
	var map: RID = root.world_3d.navigation_map
	for node: Node in stage.get_node("Room6Club").get_children():
		if node is Enemy:
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, (node as Enemy).global_position, player.global_position, true)
			if path.is_empty() or path[path.size() - 1].distance_to(player.global_position) > 1.0:
				_check("敵がプレイヤーの所まで来られる", false, node.name)
	await _defeat(stage.get_node("Room6Club"))
	await _walk_to(50.5, -82)
	await _walk_to(43.5, -83.3)
	await _walk_to(40.5, -83.3)
	await _walk_to(40.5, -89.5)
	await _walk_to(50.5, -90)
	var result: ResultScreen = current_scene.get_node("ResultScreen") as ResultScreen
	if not result.visible:
		await _walk_to(50.5, -92, 2.0)
	_check("坂から舞台に上がり、出口でクリアになる", result.visible, [player.global_position, (result.get_node("Detail") as Label).text])
	paused = false
	old_id = current_scene.get_instance_id()
	_click()
	await _wait_restart(old_id, 2.0)
	await _seconds(0.3)
	_check("クリア後のやり直しは最初から", _stage_player().global_position.z > 3.0 and not _stage_player().weapon.equipped, _stage_player().global_position)
	current_scene.queue_free()


# --- 対戦モード ---

const VERSUS_PLAYER_SCENE: String = "res://scenes/versus/versus_player.tscn"


func _test_versus_rules() -> void:
	var settings: VersusSettings = VersusSettings.new()
	settings.time_limit = 10.0
	settings.score_limit = 2
	var rules: VersusRules = VersusRules.new(settings)
	for i: int in 3:
		rules.add_player()
	rules.on_kill(0, 1)
	rules.on_kill(2, 2)
	rules.on_kill(-1, 1)
	_check("倒すと +1、自分で倒れると -1、誰でもない相手に倒されても -1", rules.score(0) == 1 and rules.score(1) == -1 and rules.score(2) == -1, [rules.score(0), rules.score(1), rules.score(2)])
	_check("順位は得点の高い順。同点は同じ順位", rules.ranking() == [0, 1, 2] and rules.rank_of(1) == 2 and rules.rank_of(2) == 2, rules.ranking())
	_check("時間が残っている間は続く", not rules.advance(9.0) and not rules.finished, rules.time_left)
	rules.on_kill(0, 2)
	_check("決めた数を倒した人が出たら終わる", rules.finished, rules.score(0))
	rules.on_kill(1, 0)
	_check("終わった後の記録は数えない", rules.score(1) == -1, rules.score(1))
	var timed: VersusRules = VersusRules.new(settings)
	_check("時間切れで終わる", timed.advance(10.5) and timed.time_left == 0.0, timed.time_left)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	var spots: Array[Vector3] = [Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(20, 0, 0)]
	_check("復活地点は、他の人からいちばん遠い所", VersusRules.choose_spawn(spots, [Vector3(1, 0, 0), Vector3(8, 0, 0)], random) == 2, "")


## 体力の自然回復。
func _test_health_regen() -> void:
	var settings: VersusSettings = load("res://config/versus_settings.tres") as VersusSettings
	var regen: HealthRegen = HealthRegen.new(settings)
	var step: float = 1.0 / 60.0
	var health: int = 100
	var elapsed: float = 0.0
	while elapsed < settings.regen_delay - 0.1:
		health += regen.advance(step, health, 200)
		elapsed += step
	_check("体力: ダメージを受けてしばらくは回復しない", health == 100, health)
	for i: int in 60:
		health += regen.advance(step, health, 200)
	_check("しばらくたつと、決めた速さで回復する", absi(health - 100 - roundi(settings.regen_per_second * 0.9)) <= 2, health)
	regen.reset()
	var before: int = health
	for i: int in 60:
		health += regen.advance(step, health, 200)
	_check("ダメージを受けると、回復を待ち直す", health == before, health)
	for i: int in 60 * 30:
		health += regen.advance(step, health, 200)
	_check("満タンを超えない", health == 200, health)
	_check("倒れている間は回復しない", regen.advance(step, 0, 200) == 0, "")


func _test_bot_brain() -> void:
	var settings: BotSettings = load("res://config/bot_settings.tres") as BotSettings
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	var brain: BotBrain = BotBrain.new(settings, random)
	brain.advance(settings.reaction_time * 0.5, true)
	_check("ボットは、見つけてすぐには撃たない", brain.state == BotBrain.State.FIGHT and not brain.can_fire(), brain.state)
	brain.advance(settings.reaction_time, true)
	_check("反応の時間がたてば撃つ", brain.can_fire(), "")
	brain.advance(0.1, false)
	_check("見失うと、すぐには撃たない", not brain.can_fire() and brain.state == BotBrain.State.FIGHT, brain.state)
	brain.advance(settings.lose_time, false)
	_check("見失ったままなら、最後に見た場所を探しに行く", brain.state == BotBrain.State.SEARCH, brain.state)
	brain.finish_search()
	_check("探し終えたら、歩き回りに戻る", brain.state == BotBrain.State.ROAM, brain.state)
	_check("向きは近い回り方で変える", is_equal_approx(BotBrain.turn_toward(3.0, -3.0, 0.1), 3.1), BotBrain.turn_toward(3.0, -3.0, 0.1))


func _spawn_versus(position: Vector3, bot: bool, character: CharacterSettings = null) -> Player:
	var player: Player = (load(VERSUS_PLAYER_SCENE) as PackedScene).instantiate() as Player
	player.character = character
	player.local = false
	if bot:
		var controller: BotController = BotController.new()
		controller.name = "Bot"
		controller.settings = load("res://config/bot_settings.tres") as BotSettings
		controller.random.seed = 1
		player.add_child(controller)
	root.add_child(player)
	player.respawn(Transform3D(Basis.IDENTITY, position), 16)
	return player


func _versus_shoot(shooter: Player, height: float, distance: float) -> void:
	shooter.pitch = atan2(height - 1.6, distance)
	await _seconds(0.3)
	shooter.input.shoot_pressed = true
	await _seconds(0.3)


func _test_versus_combat() -> void:
	await _place(Vector3(4, 0.05, 8))
	var shooter: Player = _spawn_versus(Vector3(0, 0.05, 6), false)
	var target: Player = _spawn_versus(Vector3(0, 0.05, 2), false)
	await _seconds(0.3)
	var gun: WeaponSettings = shooter.weapon.settings
	var head: int = roundi(gun.damage * gun.weak_point_multiplier)
	await _versus_shoot(shooter, 1.6, 4.0)
	_check("対戦: 他の人の頭に当たると、弱点の威力が入る", target.health == 100 - head and target.last_attacker == shooter, target.health)
	_check("撃った人は、自分の体に当たらない", shooter.health == 100 and shooter.weapon.state.ammo == gun.magazine_size - 1, [shooter.health, shooter.weapon.state.ammo])
	var downs: Array[int] = [0]
	target.died.connect(func() -> void: downs[0] += 1)
	for i: int in ceili(float(100 - head) / gun.damage):
		await _versus_shoot(shooter, 0.8, 4.0)
	_check("胴に当てて倒せる", target.health == 0 and downs[0] == 1, target.health)
	await _versus_shoot(shooter, 0.8, 4.0)
	_check("倒れた体には弾が当たらず、倒れた知らせも1回だけ", downs[0] == 1 and target.collision_layer == 0, downs[0])
	target.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 2)), 16)
	_check("生き返ると、体力と弾が戻り、また当たるようになる", target.health == 100 and target.weapon.state.ammo == gun.magazine_size and target.weapon.state.reserve == 16 and target.collision_layer != 0 and target.last_attacker == null, [target.health, target.collision_layer])
	await _versus_shoot(shooter, 1.6, 4.0)
	_check("生き返った後も当たる", target.health == 100 - head, target.health)

	# ボット: 目の前の相手に気付いて撃つ。
	target.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 2)), 16)
	shooter.queue_free()
	var bot: Player = _spawn_versus(Vector3(0, 0.05, 7), true)
	await _seconds(0.25)
	_check("ボットは、見つけてすぐには撃たない", bot.weapon.state.ammo == gun.magazine_size, bot.weapon.state.ammo)
	for i: int in 4 * Engine.physics_ticks_per_second:
		if target.health < 100:
			break
		await physics_frame
	_check("ボットは、目の前の相手を撃つ", target.health < 100 and target.last_attacker == bot, target.health)
	bot.queue_free()
	target.queue_free()
	await _seconds(0.2)


## pitch を、目から point へ向ける。
func _aim_at(player: Player, point: Vector3) -> void:
	var aim: Vector3 = player.eye_position().direction_to(point)
	player.pitch = asin(aim.y)


## 対戦の銃を手に持って使う (拾う、持ち替える、連射、散弾、しまう、殴る、蹴る)。
func _test_weapons_in_hand() -> void:
	await _place(Vector3(4, 0.05, 8))
	var me: Player = _spawn_versus(Vector3(0, 0.05, 6), false)
	var target: Player = _spawn_versus(Vector3(0, 0.05, 2), false)
	await _seconds(0.3)
	var weapon: Weapon = me.weapon
	var handgun: WeaponSettings = weapon.settings
	var rifle: WeaponSettings = load("res://config/weapons/rifle.tres") as WeaponSettings
	_check("対戦の銃: 最初はハンドガンを持つ", handgun.name_key == "WEAPON_HANDGUN" and weapon.loadout.slots[1] == null, handgun.name_key)
	_check("拾った銃に持ち替える", weapon.take(rifle, rifle.start_reserve) == Loadout.TakeResult.ADDED and weapon.settings == rifle and weapon.loadout.current == 1, weapon.loadout.current)
	_aim_at(me, target.body_center())
	me.input.shoot_pressed = true
	me.input.shoot_held = true
	await physics_frame
	await physics_frame
	_check("持ち替えた直後は撃てない", weapon.state.ammo == rifle.magazine_size, weapon.state.ammo)
	await _seconds(rifle.draw_time)
	var before: int = weapon.state.ammo
	await _seconds(0.5)
	var shots: int = before - weapon.state.ammo
	_check("連射の銃は、押している間撃ち続ける", absi(shots - 5) <= 1 and target.health < 100, [shots, target.health])
	me.input.shoot_held = false
	await physics_frame
	before = weapon.state.ammo
	await _seconds(0.3)
	_check("離すと止まる", weapon.state.ammo == before, weapon.state.ammo)

	me.input.select = 0
	await _seconds(0.1)
	_check("1 で1つ目の銃に持ち替える", weapon.settings == handgun and weapon.loadout.current == 0, weapon.loadout.current)
	me.input.select = 1
	await physics_frame
	weapon.state.start_reload()
	me.input.select = 0
	await physics_frame
	_check("持ち替えると、リロードはやめる", not weapon.loadout.states[1].is_reloading(), weapon.loadout.states[1].reload_left)

	# 散弾: 1回撃つと粒がいくつも当たる。当たった知らせは1回にまとめる。
	var shotgun: WeaponSettings = load("res://config/weapons/shotgun.tres") as WeaponSettings
	_check("2丁持っていれば、拾うには入れ替えが要る", weapon.take(shotgun, 12) == Loadout.TakeResult.NEEDS_SWAP, weapon.loadout.slots)
	_check("入れ替えると、手に持っていた銃を置く", weapon.swap(shotgun, 12) == handgun and weapon.settings == shotgun, weapon.loadout.slots)
	target.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 3)), 16)
	await _seconds(shotgun.draw_time + 0.1)
	_aim_at(me, target.body_center())
	var landed: Array[int] = [0]
	weapon.shot_landed.connect(func(_damaged: bool, _downed: bool, _weak: bool) -> void: landed[0] += 1)
	me.input.shoot_pressed = true
	await _seconds(0.1)
	_check("散弾は、近ければ何粒も当たる", 100 - target.health >= shotgun.damage * 3 and landed[0] == 1, [target.health, landed[0]])

	# しまって殴る。
	me.input.select = Loadout.HOLSTERED
	await physics_frame
	me.input.aim = true
	await physics_frame
	_check("3 で銃をしまい、のぞき込めない", weapon.holstered and not me.is_aiming, weapon.holstered)
	me.input.aim = false
	var fists: FistSettings = weapon.fist_settings
	target.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 5)), 16)
	await _seconds(fists.draw_time + 0.1)
	_aim_at(me, target.body_center())
	var ammo: int = weapon.state.ammo
	me.input.shoot_pressed = true
	await _seconds(0.05)
	_check("しまった状態で撃つと殴る", target.health == 100 - fists.punch_damage and weapon.state.ammo == ammo and target.last_attacker == me, target.health)
	me.input.shoot_pressed = true
	await _seconds(0.05)
	_check("続けて殴るには少し待つ", target.health == 100 - fists.punch_damage, target.health)
	await _seconds(fists.punch_interval)
	var far: Player = target
	far.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 3)), 16)
	await physics_frame
	_aim_at(me, far.body_center())
	me.input.shoot_pressed = true
	await _seconds(0.05)
	_check("殴る手は遠くに届かない", far.health == 100, far.health)

	# 空中ではキック。相手を押し飛ばす。
	target.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 5)), 16)
	await _seconds(fists.punch_interval)
	me.input.jump_pressed = true
	me.input.jump_held = true
	await _seconds(0.12)
	_aim_at(me, target.body_center())
	me.input.shoot_pressed = true
	await physics_frame
	await physics_frame
	var pushed: float = -target.velocity.z
	_check("空中で撃つとキックになり、相手を押し飛ばす", not me.is_on_floor() and target.health == 100 - fists.kick_damage and pushed > fists.kick_push * 0.5, [target.health, pushed])
	me.input.jump_held = false
	me.queue_free()
	target.queue_free()
	await _seconds(0.3)


## 立体の体の姿勢: 頭が当たり判定と同じ高さで、足が床に着く。歩く、蹴る、倒れる。
func _test_body_pose() -> void:
	var pose: BodyPose = BodyPose.new()
	pose.head_height = 1.6
	pose.solve()
	_check("立った体は、頭が当たり判定の高さで、両足が床に着く", absf(pose.solved_head_height() - 1.6) < 0.001 and absf(pose.foot_height(0)) < 0.01 and absf(pose.foot_height(1)) < 0.01, [pose.solved_head_height(), pose.foot_height(0)])
	pose.head_height = 0.9
	pose.crouch = 1.0
	pose.solve()
	_check("しゃがむと膝を曲げて腰を下げ、頭は当たり判定の高さ、足は床", absf(pose.solved_head_height() - 0.9) < 0.001 and absf(pose.foot_height(0)) < 0.01 and pose.torso_pitch < 0.0, [pose.solved_head_height(), pose.foot_height(0), pose.hip_height])
	pose.head_height = 1.6
	pose.crouch = 0.0
	pose.walk_amount = 1.0
	pose.walk_phase = PI * 0.5
	pose.solve()
	_check("歩くと左右の腿を反対に振る", pose.thigh[0] > 0.2 and pose.thigh[1] < -0.2, pose.thigh)
	pose.walk_amount = 0.0
	pose.holstered = true
	pose.kick = 0.5
	pose.solve()
	_check("蹴ると右の腿を前へ上げ、膝を伸ばす", pose.thigh[0] > deg_to_rad(80.0) and absf(pose.knee[0]) < 0.01, [pose.thigh[0], pose.knee[0]])
	pose.kick = 0.0
	pose.punch = 0.5
	pose.solve()
	_check("殴ると右の拳が前へ出る", pose.hands[0].z < BodyPose.FIST_HANDS[0].z - 0.3, pose.hands[0])
	pose.punch = 0.0
	pose.down = 1.0
	pose.solve()
	_check("倒れると後ろへ 90 度倒れ、腕を体の横へ下ろす", is_equal_approx(pose.fall, deg_to_rad(90.0)) and pose.hands[0].is_equal_approx(BodyPose.DOWN_HANDS[0]), pose.fall)


## 対戦の体の見た目: 頭が当たり判定の頭と重なり、しゃがんでも合う。自分の体は自分には見えない。
func _test_versus_model() -> void:
	await _place(Vector3(4, 0.05, 8))
	var other: Player = _spawn_versus(Vector3(0, 0.05, 6), false)
	await _seconds(0.3)
	var model: VersusModel = other.get_node("Model") as VersusModel
	var head: Node3D = other.get_node("Head") as Node3D
	_check("立った相手の頭の絵は、当たり判定の頭と重なる", model.head_center().distance_to(head.global_position) < 0.05 and model.visible, [model.head_center(), head.global_position])
	other.input.crouch = true
	await _seconds(0.5)
	_check("しゃがんでも、頭の絵は当たり判定の頭と重なる", model.head_center().distance_to(head.global_position) < 0.05 and head.global_position.y < other.global_position.y + 1.0, [model.head_center(), head.global_position])
	other.input.crouch = false
	other.local = true
	await _seconds(0.05)
	_check("自分の体は自分には見えない", not model.visible, model.visible)
	other.queue_free()
	await _seconds(0.1)


## キャラクター: 体の大きさに合わせた当たり判定、体力、速さ、回復、選択欄。
func _test_characters() -> void:
	var versus: VersusSettings = load("res://config/versus_settings.tres") as VersusSettings
	var names: Dictionary[String, bool] = {}
	for character: CharacterSettings in versus.characters:
		names[character.name_key] = true
	_check("キャラクターは6体で、名前が重ならない", versus.characters.size() == 6 and names.size() == 6, names.keys())
	await _place(Vector3(4, 0.05, 8))
	var bruiser: CharacterSettings = versus.characters[1]
	var glitch: CharacterSettings = versus.characters[2]
	var big: Player = _spawn_versus(Vector3(-1, 0.05, 6), false, bruiser)
	var small: Player = _spawn_versus(Vector3(1, 0.05, 6), false, glitch)
	await _seconds(0.3)
	for player: Player in [big, small]:
		var model: VersusModel = player.get_node("Model") as VersusModel
		var head: Hitbox = player.hitbox(true)
		_check("%s: 頭の絵は当たり判定の頭と重なる" % player.character.name_key, model.head_center().distance_to(head.global_position) < 0.06, [model.head_center(), head.global_position])
		_check("%s: 体力はキャラクターの値" % player.character.name_key, player.max_health == player.character.max_health and player.health == player.character.max_health, player.health)
	var big_head: float = (big.hitbox(true).get_child(0) as CollisionShape3D).shape.get("radius")
	var small_head: float = (small.hitbox(true).get_child(0) as CollisionShape3D).shape.get("radius")
	var big_body: float = (big.hitbox(false).get_child(0) as CollisionShape3D).shape.get("radius")
	var small_body: float = (small.hitbox(false).get_child(0) as CollisionShape3D).shape.get("radius")
	_check("大きいキャラクターは、頭と体の当たり判定も大きい", big_head > small_head * 1.2 and big_body > small_body * 1.3, [big_head, small_head, big_body, small_body])
	_check("目の高さは体の大きさに合う", big.head_height() > small.head_height() + 0.2, [big.head_height(), small.head_height()])
	_check("当たり判定の形は他の人と共有しない", big.hitbox(true).get_child(0) != small.hitbox(true).get_child(0) and (big.hitbox(true).get_child(0) as CollisionShape3D).shape != (small.hitbox(true).get_child(0) as CollisionShape3D).shape, "")
	_check("足の遅いキャラクターは、移動の速さが下がる", big._target_speed() < small._target_speed() * 0.95, [big._target_speed(), small._target_speed()])
	big.queue_free()
	small.queue_free()
	await _seconds(0.1)
	# 回復役は早く、速く回復する。
	var medic: CharacterSettings = versus.characters[4]
	var normal: HealthRegen = HealthRegen.new(versus)
	var quick: HealthRegen = HealthRegen.new(versus, medic)
	var normal_health: int = 100
	var quick_health: int = 100
	for i: int in 60 * 6:
		normal_health += normal.advance(1.0 / 60.0, normal_health, 400)
		quick_health += quick.advance(1.0 / 60.0, quick_health, 400)
	_check("回復役は、ほかより多く回復する", quick_health > normal_health + 10, [quick_health, normal_health])
	# 選択欄: 端から反対の端へ回り、設定に残る。
	UserSettings.set_versus_character(0)
	var picker: CharacterPicker = CharacterPicker.new()
	picker.setup(versus.characters)
	picker.step(-1)
	_check("選択欄は端から反対の端へ回り、設定に残る", picker.index == 5 and UserSettings.versus_character == 5, picker.index)
	UserSettings.load_settings()
	_check("選んだキャラクターは次の起動でも残る", UserSettings.versus_character == 5, UserSettings.versus_character)
	picker.free()
	UserSettings.set_versus_character(0)


## W-3: 手元の絵 (画面全体の5枚)、撃った絵、薬莢、リロードの絵、左利きの反転。
func _test_gun_view() -> void:
	await _place(Vector3(4, 0.05, 8))
	var me: Player = _spawn_versus(Vector3(0, 0.05, 6), false)
	me.local = true
	await _seconds(0.4)
	var weapon: Weapon = me.weapon
	var view: CanvasLayer = weapon.get_node("View") as CanvasLayer
	var sprite: Sprite2D = weapon.get_node("View/Gun/Sprite") as Sprite2D
	_check("対戦の銃は画面全体の絵を5枚並べて持ち、左上に置く", sprite.hframes == 5 and not sprite.centered and sprite.frame == Weapon.FRAME_IDLE, [sprite.hframes, sprite.centered, sprite.frame])
	me.input.shoot_pressed = true
	await physics_frame
	await process_frame
	var casings: int = view.get_children().filter(func(node: Node) -> bool: return node is Casing).size()
	_check("撃つと撃った瞬間の絵になり、薬莢が飛ぶ", sprite.frame == Weapon.FRAME_FIRE and casings == 1, [sprite.frame, casings])
	await _seconds(0.2)
	_check("少したつと構えの絵に戻る", sprite.frame == Weapon.FRAME_IDLE, sprite.frame)
	await _seconds(1.0)
	casings = view.get_children().filter(func(node: Node) -> bool: return node is Casing).size()
	_check("薬莢はしばらくすると消える", casings == 0, casings)
	weapon.state.ammo = 0
	await _seconds(0.05)
	_check("ハンドガンは撃ち尽くすと遊底が下がったまま", sprite.frame == Weapon.FRAME_CYCLE, sprite.frame)
	weapon.reload()
	await _seconds(weapon.settings.reload_time * 0.4)
	_check("リロードの途中は弾倉を抜いた絵になる", sprite.frame == Weapon.FRAME_RELOAD_OUT, sprite.frame)
	UserSettings.set_left_handed(true)
	await _seconds(0.05)
	_check("左手の設定では、手元の画面を左右反転する", view.transform == Weapon.MIRROR, view.transform)
	UserSettings.set_left_handed(false)
	await _seconds(0.05)
	_check("右手に戻すと反転しない", view.transform == Transform2D.IDENTITY, view.transform)
	me.queue_free()
	await _seconds(0.1)


func _versus_main() -> VersusMain:
	return current_scene as VersusMain


func _test_versus_match() -> void:
	for action: StringName in InputMap.get_actions():
		Input.action_release(action)
	change_scene_to_file(Title.SCENE_PATH)
	await _seconds(0.3)
	var title: Title = current_scene as Title
	_check("タイトル画面から始まる", title != null and ProjectSettings.get_setting("application/run/main_scene") == Title.SCENE_PATH, current_scene)
	title.versus_button.pressed.emit()
	await _seconds(0.1)
	var title_music: MusicPlayer = title.get_node("Music") as MusicPlayer
	_check("タイトル画面ではタイトルの曲が流れる", title_music.current() == title_music.settings.title and title_music.title_screen, title_music.current())
	_check("タイトルの背景は動き、対戦の選択画面では文字の後ろを暗く塗る", title.backdrop.time > 0.2 and title.backdrop.cover.has_area(), [title.backdrop.time, title.backdrop.cover])
	_check("対戦を選ぶと、遊び方を選ぶ画面になる", title.bots_button.is_visible_in_tree() and title.host_button.is_visible_in_tree() and title.join_button.is_visible_in_tree() and not title.single_button.is_visible_in_tree(), title.bots_button.is_visible_in_tree())
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(320, 180))
	var preview_rect: Rect2 = title.map_preview.get_global_rect()
	var overlaps: Array = []
	for button: Control in [title.bots_button, title.steam_button, title.host_button, title.join_button, title.address_edit]:
		if button.get_global_rect().intersects(preview_rect):
			overlaps.append(button.name)
	var back: Button = title.bots_button.get_parent().get_parent().get_parent().get_child(-1) as Button
	_check("対戦の選択画面: マップの絵はボタンに重ならず、戻るボタンまで画面に入る", title.map_preview.is_visible_in_tree() and overlaps.is_empty() and screen.encloses(preview_rect) and back != null and screen.encloses(back.get_global_rect()), [overlaps, preview_rect, back.get_global_rect() if back else null])
	title.character_picker.step(1)
	_check("対戦の画面でキャラクターを選ぶと、設定に残る", title.character_picker.is_visible_in_tree() and UserSettings.versus_character == 1, UserSettings.versus_character)
	# 紹介の画面: 回る体の絵と技の説明を出し、決定で選ぶ。戻るなら選び直さない。
	title.character_picker.open_screen()
	var picker_screen: CharacterScreen = title.character_picker.screen
	await _seconds(0.2)
	var shown: Player = picker_screen.portrait.body() if picker_screen else null
	_check("紹介の画面を開くと、選んでいるキャラクターの体が映る (他の人の一覧には入らない)", shown != null and shown.character == title.character_picker.characters[1] and not shown.is_in_group("versus_players") and not shown.is_in_group("player"), shown)
	_check("紹介の画面に、スキルと ULT の説明が出る", not picker_screen._skill_text.text.is_empty() and not picker_screen._ult_text.text.is_empty() and picker_screen._skill_text.text != picker_screen.characters[1].skill.description_key, picker_screen._skill_text.text)
	picker_screen.step(1)
	picker_screen.back_button.pressed.emit()
	await process_frame
	_check("戻るで閉じると、選び直さない", not is_instance_valid(picker_screen) and UserSettings.versus_character == 1, UserSettings.versus_character)
	title.character_picker.open_screen()
	picker_screen = title.character_picker.screen
	picker_screen.show_index(4)
	picker_screen.decide_button.pressed.emit()
	await process_frame
	_check("決定で閉じると、そのキャラクターを選ぶ", not is_instance_valid(picker_screen) and UserSettings.versus_character == 4 and title.character_picker.index == 4, UserSettings.versus_character)
	title.character_picker.select(1)
	# 以下は試験場の配置 (銃の名前や位置) を使う。
	UserSettings.set_versus_map(_map_index("MAP_ARENA"))
	title.bots_button.pressed.emit()
	await _seconds(1.0)
	var main: VersusMain = _versus_main()
	_check("対戦を選ぶと、人1人とボット7体の試合が始まる", main != null and main.players.size() == 8 and main.local_player.local and main.players.filter(func(p: Player) -> bool: return p.local).size() == 1, current_scene)
	var bruiser: CharacterSettings = main.settings.characters[1]
	var bot_characters_ok: bool = main.characters.size() == 8
	for slot: int in main.characters.size():
		bot_characters_ok = bot_characters_ok and main.characters[slot] >= 0 and main.characters[slot] < main.settings.characters.size() and main.players[slot].character == main.settings.characters[main.characters[slot]]
	_check("自分は選んだキャラクターで、ボットは6体の中から選ばれる", main.local_player.character == bruiser and main.local_player.max_health == bruiser.max_health and bot_characters_ok, main.characters)
	UserSettings.set_versus_character(0)
	var spread: float = INF
	for a: Player in main.players:
		for b: Player in main.players:
			if a != b:
				spread = minf(spread, a.global_position.distance_to(b.global_position))
	_check("最初は全員が別々の場所にいる", spread > 2.0, spread)
	await _seconds(0.1)
	_check("対戦の試合中は戦闘の曲", main.music.mood.combat, "")

	# 床の銃: 触れると拾って持ち替え、しばらくするとまた現れる。2丁持っていれば、調べるで入れ替える。
	var me_first: Player = main.local_player
	var hud_first: VersusHud = current_scene.get_node("Hud") as VersusHud
	var smg_pickup: GunPickup = current_scene.find_child("SmgNorth", true, false) as GunPickup
	var away: Vector3 = me_first.global_position
	me_first.global_position = smg_pickup.global_position + Vector3(0, 0.05, 0)
	await _seconds(0.2)
	_check("対戦: 床の銃に触れると拾って持ち替える", me_first.weapon.settings == smg_pickup.gun and not smg_pickup.is_available() and me_first.weapon.loadout.slots[0].name_key == "WEAPON_HANDGUN", me_first.weapon.loadout.slots)
	me_first.global_position = away
	smg_pickup.time_left = 0.05
	await _seconds(0.2)
	_check("拾われた銃は、時間がたつとまた現れる", smg_pickup.is_available(), smg_pickup.time_left)
	var rifle_pickup: GunPickup = current_scene.find_child("RifleWest", true, false) as GunPickup
	me_first.global_position = rifle_pickup.global_position + Vector3(0, 0.05, 0)
	await _seconds(0.3)
	_check("2丁持っていれば、触れただけでは拾わず、案内が出る", rifle_pickup.is_available() and me_first.weapon.loadout.has(rifle_pickup.gun) < 0 and hud_first.hint_label.text.contains(tr("WEAPON_RIFLE")), hud_first.hint_label.text)
	var dropped_before: int = main._guns.size()
	me_first.input.interact_pressed = true
	await _seconds(0.2)
	var dropped_gun: GunPickup = null
	for gun: GunPickup in main._guns.values():
		if gun.dropped:
			dropped_gun = gun
	_check("調べるで、手に持っている銃と入れ替え、置いた銃が床に出る", me_first.weapon.settings == rifle_pickup.gun and me_first.weapon.loadout.has(smg_pickup.gun) < 0 and dropped_gun != null and dropped_gun.gun == smg_pickup.gun and main._guns.size() == dropped_before + 1 and hud_first.hint_label.text.contains(tr("WEAPON_SMG")), [me_first.weapon.loadout.slots, main._guns.size()])
	dropped_gun.time_left = 0.05
	await _seconds(0.2)
	_check("置いた銃は、時間がたつと消える", not main._guns.values().has(dropped_gun), main._guns.size())
	me_first.global_position = away
	await _seconds(0.1)
	var downs: Array[int] = [0]
	for player: Player in main.players:
		player.died.connect(func() -> void: downs[0] += 1)
	await _seconds(30.0)
	var total: int = 0
	for id: int in main.players.size():
		total += main.rules.score(id)
	_check("ボット同士で撃ち合い、倒した数が記録される", downs[0] >= 2 and total > 0, [downs[0], total])

	# 自分が倒されると、倒した相手と復活までの時間が出て、離れた場所で生き返る。
	var me: Player = main.local_player
	var bot: Player = main.players[1]
	if me.health <= 0:
		await _seconds(main.settings.respawn_delay + 0.2)
	# 生き返った直後の守りが切れるまで待つ。
	await _until(func() -> bool: return me.health > 0 and me.protected_left <= 0.0, 10.0)
	var bot_score: int = main.rules.score(1)
	var hud: VersusHud = current_scene.get_node("Hud") as VersusHud
	me.take_damage(1000, bot)
	await _seconds(0.2)
	_check("倒した相手に 1 点が入る", main.rules.score(1) == bot_score + 1, main.rules.score(1))
	_check("倒した相手と、復活までの時間が出る", hud.down_label.text.contains(main.display_name(bot)) and hud.down_label.text.contains("3"), hud.down_label.text)
	var drops: int = current_scene.find_children("*", "ItemPickup", true, false).size()
	_check("倒れた人は弾を落とす", drops > 0, drops)
	await _seconds(main.settings.respawn_delay)
	var on_spawn: bool = false
	for marker: Node in get_nodes_in_group("spawn_points"):
		if Vector2((marker as Node3D).global_position.x - me.global_position.x, (marker as Node3D).global_position.z - me.global_position.z).length() < 0.5:
			on_spawn = true
	_check("決めた時間で、復活地点に生き返る", me.health == me.max_health and on_spawn and me.weapon.state.reserve >= main.settings.spawn_reserve, [me.health, me.global_position, me.weapon.state.reserve])
	_check("生き返ると、倒れた表示は消える", hud.down_label.text == "", hud.down_label.text)

	# 生き返った直後は撃たれても減らない。自分が撃つと終わる。体力はしばらくすると回復する。
	_check("生き返った直後は守られ、残り時間が出る", me.is_protected() and hud.protection_label.visible, me.protected_left)
	me.take_damage(50, bot)
	_check("守られている間は、撃たれても体力が減らない", me.health == me.max_health, me.health)
	me.input.shoot_pressed = true
	await _seconds(0.1)
	_check("自分が撃つと、守りは終わる", not me.is_protected() and not hud.protection_label.visible, me.protected_left)
	for other: Player in main.players:
		if other != me:
			other.global_position = Vector3(0, -50, 0)
			other.simulate = false
	for placed: Node in current_scene.find_children("*", "AbilityDeployable", true, false):
		placed.queue_free()
	me.take_damage(60, bot)
	await _seconds(main.settings.regen_delay - 0.5)
	_check("撃たれてしばらくは、体力が戻らない", me.health == me.max_health - 60, me.health)
	await _seconds(1.5)
	_check("しばらく撃たれなければ、体力が戻り始める", me.health > me.max_health - 60, me.health)

	# 時間切れで終わり、順位が出る。
	main.rules.time_left = 0.1
	await _seconds(0.3)
	_check("時間切れで試合が終わり、止まる", main.phase == VersusMain.Phase.ENDED and paused, main.phase)
	_check("全員の順位が出る", hud.result_panel.visible and hud._result_rows.get_child_count() == 8 * 3, hud._result_rows.get_child_count())
	var old_id: int = current_scene.get_instance_id()
	hud.again_requested.emit()
	await _wait_restart(old_id, 2.0)
	await _seconds(0.5)
	_check("もう一度を選ぶと、新しい試合が始まる", _versus_main() != null and not paused and _versus_main().rules.time_left > _versus_main().settings.time_limit - 1.0, current_scene)

	# 一時停止メニューからタイトルへ戻る。
	await _press_key(KEY_ESCAPE)
	_check("対戦中も Esc で一時停止する", paused, paused)
	(current_scene.get_node("PauseMenu") as PauseMenu).quit_requested.emit()
	await _seconds(0.3)
	_check("タイトルへ戻れる", current_scene is Title and not paused, current_scene)
	(current_scene as Title).single_button.pressed.emit()
	await _seconds(0.5)
	_check("1人用を選ぶと、ステージ1が始まる", current_scene.scene_file_path == Title.SINGLE_SCENE_PATH, current_scene.scene_file_path)
	current_scene.queue_free()


## 通信の部品 (入力の詰め方、入力の列、先に動かした記録、体の位置の記録、巻き戻しの当たり)。
func _test_net_parts() -> void:
	var input: PlayerInput = PlayerInput.new()
	input.move = Vector2(0.5, -1.0)
	input.jump_pressed = true
	input.aim = true
	input.shoot_pressed = true
	var packet: Array = NetInput.encode(7, input, 1.5, -0.2, 3.25)
	var copy: PlayerInput = PlayerInput.new()
	NetInput.apply(packet, copy)
	_check("入力を詰めて戻すと、同じ入力になる", NetInput.is_valid(packet) and NetInput.seq_of(packet) == 7 and copy.jump_pressed and copy.aim and copy.shoot_pressed and not copy.sprint and copy.move.is_equal_approx(input.move.limit_length(1.0)) and NetInput.yaw_of(packet) == 1.5 and is_equal_approx(NetInput.pitch_of(packet), -0.2) and NetInput.view_time_of(packet) == 3.25, packet)
	for select: int in [PlayerInput.SELECT_NONE, Loadout.HOLSTERED, 0, 1]:
		input.select = select
		input.shoot_held = select == 1
		input.interact_pressed = select == 0
		NetInput.apply(NetInput.encode(8, input, 0.0, 0.0, 0.0), copy)
		_check("持ち替え、押し続け、調べるも届く (%d)" % select, copy.select == select and copy.shoot_held == (select == 1) and copy.interact_pressed == (select == 0), copy.select)
	input.select = PlayerInput.SELECT_NONE
	_check("形の違う入力は受け取らない", not NetInput.is_valid([1, 2, 3]) and not NetInput.is_valid("x") and not NetInput.is_valid([0, NAN, 0, 0, 0, 0, 0]) and not NetInput.is_valid([0, 0, 0, 0, INF, 0, 0]), "")

	var queue: InputQueue = InputQueue.new()
	_check("何も届いていなければ、入力は空", queue.next().is_empty(), "")
	var packets: Array[Array] = []
	for seq: int in range(1, 6):
		packets.append(NetInput.encode(seq, input, 0.0, 0.0, 0.0))
	# 重ねて送った分は1回だけ使い、順番どおりに使う。
	queue.push(packets[1])
	queue.push(packets[0])
	queue.push(packets[1])
	var order: Array[int] = [NetInput.seq_of(queue.next()), NetInput.seq_of(queue.next())]
	_check("入力は番号の順に1回ずつ使う", order == [1, 2] and queue.waiting_count() == 0, order)
	_check("届かない間は空を返し、繰り返さない", queue.next().is_empty() and queue.last_seq == 2, queue.last_seq)
	queue.push(packets[0])
	queue.push(packets[4])
	_check("古い入力は捨て、抜けた番号は飛ばす", NetInput.seq_of(queue.next()) == 5 and queue.waiting_count() == 0, queue.last_seq)
	for seq: int in range(10, 20):
		queue.push(NetInput.encode(seq, input, 0.0, 0.0, 0.0))
	_check("たまりすぎたら、古い分を飛ばす", NetInput.seq_of(queue.next()) == 20 - InputQueue.MAX_WAITING and queue.waiting_count() == InputQueue.MAX_WAITING - 1, queue.last_seq)

	var prediction: Prediction = Prediction.new()
	for seq: int in 5:
		prediction.record(seq, Vector3(seq, 0, 0))
	var small: Vector3 = prediction.correction(1, Vector3(1.1, 0, 0), 0.3)
	var large: Vector3 = prediction.correction(2, Vector3(3, 0, 0), 0.3)
	_check("小さなずれは直さず、大きなずれは直す", small == Vector3.ZERO and large.is_equal_approx(Vector3(1, 0, 0)) and prediction.size() == 2, [small, large])
	var later: Vector3 = prediction.correction(3, Vector3(4, 0, 0), 0.3)
	_check("直したら、後の記録も同じだけずらす", later == Vector3.ZERO, later)

	var history: PoseHistory = PoseHistory.new()
	history.add(PoseHistory.Pose.new(1.0, Vector3(0, 0, 0), 0.0, 0.0, 1.8, true, 0))
	history.add(PoseHistory.Pose.new(1.4, Vector3(4, 0, 0), 0.0, 0.0, 1.8, true, 0))
	history.add(PoseHistory.Pose.new(1.8, Vector3(20, 0, 0), 0.0, 0.0, 1.8, true, 1))
	_check("記録の間の時刻は、前後から求める", history.sample(1.2).position.is_equal_approx(Vector3(2, 0, 0)) and history.sample(0.0).position == Vector3.ZERO and history.sample(9.0).position.x == 20.0, history.sample(1.2).position)
	_check("生き返る前と後の間は補わない", history.sample(1.6).position.x == 20.0, history.sample(1.6).position)

	var pose: PoseHistory.Pose = PoseHistory.Pose.new(0.0, Vector3(0, 0, -10), 0.0, 0.0, 1.8, true, 0)
	var eye: Vector3 = Vector3(0, 1.0, 0)
	var body_hit: Array = LagCompensation.hit_body(eye, Vector3.FORWARD, 100.0, pose)
	var head_hit: Array = LagCompensation.hit_body(eye, eye.direction_to(Vector3(0, 1.6, -10)), 100.0, pose)
	var miss: Array = LagCompensation.hit_body(eye, eye.direction_to(Vector3(0.6, 1.0, -10)), 100.0, pose)
	var short: Array = LagCompensation.hit_body(eye, Vector3.FORWARD, 5.0, pose)
	_check("巻き戻した体に、胴と頭の当たりを計算する", body_hit.size() == 2 and not body_hit[1] and absf(body_hit[0] - 9.65) < 0.01 and head_hit.size() == 2 and head_hit[1], [body_hit, head_hit])
	_check("体の外や、届かない距離では当たらない", miss.is_empty() and short.is_empty(), [miss, short])
	pose.alive = false
	_check("倒れている体には当たらない", LagCompensation.hit_body(eye, Vector3.FORWARD, 100.0, pose).is_empty(), "")


## 通信のつながり (版の確認、届くまでの遅れ、抜けたときの知らせ)。
func _test_net_session() -> void:
	var settings: NetSettings = (load("res://config/net_settings.tres") as NetSettings).duplicate()
	settings.simulated_latency = 0.05
	var host: NetSession = NetSession.new(settings)
	root.add_child(host)
	_check("部屋を立てられる", host.host(7787, "127.0.0.1") == OK, "")
	var events: Array[String] = []
	var received: Array[float] = []
	host.peer_joined.connect(func(_id: int) -> void: events.append("joined"))
	host.peer_left.connect(func(_id: int) -> void: events.append("left"))
	host.message.connect(func(_from: int, kind: String, _data: Variant) -> void:
		if kind == "ping":
			received.append(host.time)
	)

	var old: NetSession = NetSession.new(settings)
	old.version = "old"
	root.add_child(old)
	var reasons: Array[String] = []
	old.join_failed.connect(func(reason: String) -> void: reasons.append(reason))
	old.join("127.0.0.1", 7787)
	await _until(func() -> bool: return not reasons.is_empty(), 3.0)
	_check("版が違うと部屋に入れない", reasons == ["NET_VERSION"] and events.is_empty(), reasons)
	old.queue_free()

	var client: NetSession = NetSession.new(settings)
	root.add_child(client)
	var joined: Array[bool] = [false]
	client.joined.connect(func() -> void: joined[0] = true)
	client.join("127.0.0.1", 7787)
	await _until(func() -> bool: return joined[0], 3.0)
	_check("同じ版なら部屋に入れる", joined[0] and events == ["joined"] and host.peers().size() == 1, events)
	var sent_at: float = host.time
	client.send(0, "ping", null)
	await _until(func() -> bool: return not received.is_empty(), 2.0)
	_check("試験用の遅れの分だけ遅れて届く", not received.is_empty() and received[0] - sent_at >= 0.05 - 0.001, received)
	client.queue_free()
	await _until(func() -> bool: return events.has("left"), 3.0)
	_check("参加者が抜けると、部屋に知らせが来る", events.has("left") and host.peers().is_empty(), events)
	host.queue_free()
	await _seconds(0.1)


## 部屋と参加者を、同じプログラムの別々の世界に並べて試合をする。
func _test_net_match() -> void:
	var versus: VersusSettings = (load("res://config/versus_settings.tres") as VersusSettings).duplicate()
	versus.bot_count = 1
	versus.respawn_delay = 0.5
	var net: NetSettings = (load("res://config/net_settings.tres") as NetSettings).duplicate()
	net.simulated_latency = 0.05
	var scene: PackedScene = load(Title.VERSUS_SCENE_PATH) as PackedScene
	var mains: Array[VersusMain] = []
	for mode: VersusMain.Mode in [VersusMain.Mode.HOST, VersusMain.Mode.CLIENT]:
		var view: SubViewport = SubViewport.new()
		view.own_world_3d = true
		view.size = Vector2i(320, 180)
		root.add_child(view)
		VersusMain.next_mode = mode
		VersusMain.next_map = _map_index("MAP_ARENA")
		VersusMain.next_address = "127.0.0.1"
		var main: VersusMain = scene.instantiate() as VersusMain
		main.settings = versus
		main.net_settings = net
		main.port = 7788
		main.bind_address = "127.0.0.1"
		main.server_only = mode == VersusMain.Mode.HOST
		main.read_device = false
		view.add_child(main)
		mains.append(main)
	VersusMain.next_mode = VersusMain.Mode.OFFLINE
	var host: VersusMain = mains[0]
	var client: VersusMain = mains[1]
	await _until(func() -> bool: return client.phase == VersusMain.Phase.LOBBY, 3.0)
	_check("部屋に入ると、待合室で開始を待つ", host.phase == VersusMain.Phase.LOBBY and client.phase == VersusMain.Phase.LOBBY and host.session.peers().size() == 1, [host.phase, client.phase])
	# 参加者が待合室でキャラクターを選び直すと、部屋へ伝わる。
	UserSettings.set_versus_character(4)
	client.send_character()
	await _until(func() -> bool: return host._chosen.get(client.session.my_id(), -1) == 4, 2.0)
	_check("待合室で選んだキャラクターは部屋へ伝わる", host._chosen.get(client.session.my_id(), -1) == 4 and client._hud.character_picker.visible, host._chosen)
	host._start_match()
	await _until(func() -> bool: return client.phase == VersusMain.Phase.PLAYING, 2.0)
	_check("部屋の選んだマップが、参加者でも読み込まれる", client.map_index == host.map_index and host.map_index == _map_index("MAP_ARENA") and client.get_node("World/Map").scene_file_path == host.get_node("World/Map").scene_file_path, [host.map_index, client.map_index])
	var me: Player = client.local_player
	_check("試合が始まると、人とボットで枠が埋まる", client.players.size() == 2 and host.players.size() == 2 and me != null and client.my_slot == 0 and me.simulate and not client.players[1].simulate and host.owners[0] == client.session.my_id() and host.owners[1] == VersusMain.BOT_OWNER, [client.players.size(), client.my_slot])
	_check("選んだキャラクターで試合に出て、両方で同じに見える", host.characters[0] == 4 and client.characters[0] == 4 and me.character == versus.characters[4] and me.max_health == versus.characters[4].max_health and host.characters[1] >= 0 and host.characters[1] < versus.characters.size() and client.characters[1] == host.characters[1], [host.characters, client.characters])
	# 持ち替えは撃たなくても、他の人の画面の体に出る。
	var rifle: WeaponSettings = load("res://config/weapons/rifle.tres") as WeaponSettings
	host.players[1].weapon.take(rifle, 30)
	var shown: VersusModel = client.players[1].get_node("Model") as VersusModel
	await _until(func() -> bool: return shown._shown_gun == rifle, 1.0)
	_check("相手が持ち替えた銃は、撃つ前から参加者の画面に出る", shown._shown_gun == rifle and not shown._shown_holstered, shown._shown_gun)
	UserSettings.set_versus_character(0)
	_check("部屋の、参加者の体は入力で動く", host.players[0].local == false and host.players[0].device_input == false and host._queues.has(0), host._queues.keys())

	# 的にする体: ボットの頭脳を外し、部屋の側で入力を入れて動かす。
	var target: Player = host.players[1]
	target.get_node("Bot").free()
	target.input.clear()
	var me_on_host: Player = host.players[0]
	for player: Player in [me, me_on_host]:
		player.global_position = Vector3(-20, 0, -16)
		player.yaw = -PI / 2.0
		player.velocity = Vector3.ZERO
	target.global_position = Vector3(-12, 0, -8)
	target.yaw = 0.0
	client._prediction.clear()
	await _seconds(0.5)

	# 自分の体は入力したらすぐ動き、少し遅れて部屋の計算も同じ所に来る。
	var start: Vector3 = me.global_position
	var host_start: Vector3 = me_on_host.global_position
	me.input.move = Vector2(0, -1)
	await physics_frame
	await physics_frame
	var moved_now: float = me.global_position.distance_to(start)
	var host_moved_now: float = me_on_host.global_position.distance_to(host_start)
	_check("自分の体は、入力したその場で動く (部屋はまだ)", moved_now > 0.03 and host_moved_now < 0.001, [moved_now, host_moved_now])
	await _seconds(0.6)
	me.input.move = Vector2.ZERO
	await _seconds(0.6)
	var gap: float = me.global_position.distance_to(me_on_host.global_position)
	_check("止まると、部屋の計算と自分の体が同じ所に来る", gap < 0.05 and me.global_position.distance_to(start) > 1.5, [gap, me.global_position])

	# 横へ走る相手を、自分の画面に映っている位置で撃つと、部屋でも当たる。
	target.input.move = Vector2(0, -1)
	var landed: Array[bool] = []
	me.weapon.shot_landed.connect(func(damaged: bool, _downed: bool, _weak: bool) -> void: landed.append(damaged))
	await _seconds(0.5)
	var puppet: Player = client.players[1]
	var aim: Vector3 = me.eye_position().direction_to(puppet.body_center())
	me.yaw = atan2(-aim.x, -aim.z)
	me.pitch = asin(aim.y)
	var behind: float = Vector2(target.global_position.x - puppet.global_position.x, target.global_position.z - puppet.global_position.z).length()
	me.input.shoot_pressed = true
	await _seconds(0.4)
	target.input.move = Vector2.ZERO
	_check("見えている相手は、部屋より遅れて映る", behind > LagCompensation.BODY_RADIUS, behind)
	_check("遅れて映った相手を撃っても、部屋で当たる", target.health < target.max_health and landed.has(true), [target.health, landed])
	_check("部屋で減った体力が、参加者の画面にも届く", puppet.health == target.health, [puppet.health, target.health])

	# 部屋で倒すと、得点、倒した知らせ、落ちた弾、復活が参加者に届く。
	target.take_damage(1000, me_on_host)
	await _seconds(0.3)
	_check("倒した記録が参加者に届く", client.rules.score(0) == 1 and host.rules.score(0) == 1 and client._drops.size() == 1 and puppet.health == 0, [client.rules.score(0), client._drops.size(), puppet.health])
	await _seconds(0.6)
	_check("相手が生き返ると、参加者の画面でも生き返る", puppet.health == puppet.max_health and client._lives[1] == 1 and target.health == target.max_health, [puppet.health, client._lives])
	me_on_host.take_damage(1000, target)
	await _seconds(0.3)
	_check("自分が倒されると、倒した相手が出る", me.health == 0 and client._hud.down_label.text.contains(client.display_name(puppet)), [me.health, client._hud.down_label.text])
	await _seconds(0.6)
	_check("自分も決めた時間で生き返る", me.health == me.max_health and client._hud.down_label.text == "" and me.global_position.distance_to(me_on_host.global_position) < 0.5, [me.health, me.global_position])

	# 技: 参加者が押したスキルは部屋で効き、使った回数とたまり具合は参加者にも届く。置いた物は参加者の画面にも出る。
	me_on_host.health = 60
	await _seconds(0.2)
	me.input.skill_pressed = true
	await _seconds(0.5)
	_check("技: 参加者のスキルは部屋で効き、使った回数がそろう", me_on_host.health >= 60 + me_on_host.abilities.skill.heal_amount and me_on_host.abilities.skill_uses == 1 and me.abilities.skill_uses == 1 and me.abilities.skill_left > 0.0, [me_on_host.health, me_on_host.abilities.skill_uses, me.abilities.skill_uses])
	me_on_host.abilities.ult_charge = 0.75
	await _seconds(0.3)
	_check("技: ULT のたまり具合は部屋から届く", me.abilities.ult_charge > 0.7, me.abilities.ult_charge)
	var sentry: AbilitySettings = load("res://config/abilities/android_sentry.tres") as AbilitySettings
	for side: VersusMain in [host, client]:
		side.players[1].abilities.ult = sentry
	target.abilities.ult_charge = 1.0
	(target.get_node("Abilities") as AbilityUser).use(AbilityState.Slot.ULT)
	await _seconds(0.4)
	var shown_turret: AbilityTurret = client._deployables.get(0) as AbilityTurret
	_check("技: 部屋で置いた砲台は、参加者の画面にも出る (当たりは部屋が決める)", host._deployables.size() == 1 and (host._deployables[0] as AbilityDeployable).authority and shown_turret != null and not shown_turret.authority, [host._deployables.size(), client._deployables.size()])
	(host._deployables[0] as AbilityDeployable).take_damage(sentry.deploy_health, null)
	await _seconds(0.3)
	_check("技: 部屋で壊れた砲台は、参加者の画面からも消える", host._deployables.is_empty() and client._deployables.is_empty(), [host._deployables.size(), client._deployables.size()])

	# 床の銃は部屋が拾う判定をし、拾った銃は参加者の手にも届く。
	var smg_host: GunPickup = host.find_child("SmgNorth", true, false) as GunPickup
	var smg_client: GunPickup = client.find_child("SmgNorth", true, false) as GunPickup
	for player: Player in [me, me_on_host]:
		player.global_position = smg_host.global_position + Vector3(0, 0.05, 0)
		player.velocity = Vector3.ZERO
	client._prediction.clear()
	await _seconds(0.5)
	_check("通信: 部屋で拾った銃が、参加者の手にも届く", me_on_host.weapon.settings == smg_host.gun and me.weapon.settings == smg_client.gun and not smg_client.is_available() and not smg_host.is_available(), [me_on_host.weapon.settings.name_key, me.weapon.settings.name_key])

	# 試合中は、新しく部屋に入れない。
	var late: NetSession = NetSession.new(net)
	root.add_child(late)
	var reasons: Array[String] = []
	late.join_failed.connect(func(reason: String) -> void: reasons.append(reason))
	late.join("127.0.0.1", 7788)
	await _until(func() -> bool: return not reasons.is_empty(), 3.0)
	_check("試合中は部屋に入れない", reasons == ["NET_IN_MATCH"], reasons)
	late.queue_free()

	# 参加者が抜けると、その枠はボットが引き継ぐ。
	client.get_parent().queue_free()
	await _until(func() -> bool: return host.owners[0] == VersusMain.BOT_OWNER, 3.0)
	_check("抜けた人の枠は、ボットが引き継ぐ", host.owners[0] == VersusMain.BOT_OWNER and me_on_host.has_node("Bot"), host.owners)
	host.get_parent().queue_free()
	await _seconds(0.2)


## 条件が満たされるか、limit 秒たつまで待つ。
func _until(condition: Callable, limit: float) -> void:
	var ticks: int = 0
	while not condition.call() and ticks < limit * Engine.physics_ticks_per_second:
		await physics_frame
		ticks += 1


## Steam につながらないとき (自動テストでは Steam を使わない) は、Steam の遊び方だけが使えない。
func _test_net_steam_missing() -> void:
	_check("自動テストでは Steam につながない", not SteamLink.started, SteamLink.failure)
	change_scene_to_file(Title.SCENE_PATH)
	await _seconds(0.3)
	var title: Title = current_scene as Title
	_check("Steam につながらなければ、Steam で部屋を立てるは押せない", title.steam_button.disabled and not title.host_button.disabled, title.steam_button.disabled)
	VersusMain.next_transport = VersusMain.Transport.STEAM
	title._start_versus(VersusMain.Mode.HOST, VersusMain.Transport.STEAM)
	await _seconds(0.5)
	var main: VersusMain = _versus_main()
	_check("Steam につながらないと、その知らせが出る", main != null and main.phase == VersusMain.Phase.CLOSED and main._hud.lobby_label.text == tr("NET_STEAM_MISSING"), main.phase if main else null)
	VersusMain.next_transport = VersusMain.Transport.DIRECT
	VersusMain.next_mode = VersusMain.Mode.OFFLINE
	Title.go_to(self)
	await _seconds(0.3)


## 前進の2つ目の割り当てにホイールを使う。1目盛りごとに1回の更新だけ前へ進み、空中ならタップストレイフになる。
func _test_wheel_forward() -> void:
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	_check("ホイールは前進とジャンプの2つ目にだけ割り当てられる", UserSettings.can_bind(wheel, &"move_forward_alt") and UserSettings.can_bind(wheel, &"jump_alt") and not UserSettings.can_bind(wheel, &"jump") and not UserSettings.can_bind(wheel), "")
	_check("前進 (2つ目) は最初は割り当てなし", UserSettings.event_of(&"move_forward_alt") == null and UserSettings.describe(null) == "-", UserSettings.event_of(&"move_forward_alt"))
	UserSettings.bind(&"move_forward_alt", wheel)
	UserSettings.load_settings()
	var saved: InputEventMouseButton = UserSettings.event_of(&"move_forward_alt") as InputEventMouseButton
	_check("ホイールの割り当てを保存し、次の起動でも使う", saved != null and saved.button_index == MOUSE_BUTTON_WHEEL_DOWN and UserSettings.describe(saved) == tr("MOUSE_BUTTON_5"), saved)

	var input: PlayerInput = PlayerInput.new()
	input.forward_pulse = true
	input.read_local()
	var first: Vector2 = input.move
	input.read_local()
	_check("ホイールの1目盛りで、1回の更新だけ前へ進む", first == Vector2(0, -1) and input.move == Vector2.ZERO, [first, input.move])

	# 空中で横へ飛びながらホイールを回すと、前へ向きが曲がる。
	var floor_box: StaticBody3D = _spawn_box(Vector3(0, -0.25, 0), Vector3(40, 0.5, 40))
	await _place(FAR + Vector3(0, 0.05, 0))
	Input.action_press("jump")
	await physics_frame
	Input.action_release("jump")
	await _seconds(0.1)
	_player.velocity = Vector3(8, _player.velocity.y, 0)
	var before: Vector3 = Vector3(_player.velocity.x, 0, _player.velocity.z)
	Input.parse_input_event(wheel)
	var released: InputEventMouseButton = wheel.duplicate() as InputEventMouseButton
	released.pressed = false
	Input.parse_input_event(released)
	await physics_frame
	await physics_frame
	var after: Vector3 = Vector3(_player.velocity.x, 0, _player.velocity.z)
	var turned: float = rad_to_deg(absf(before.signed_angle_to(after, Vector3.UP)))
	_check("空中でホイールを回すと、前へ向きが曲がる (タップストレイフ)", not _player.is_on_floor() and absf(turned - _player.settings.tap_strafe_turn) < 6.0 and after.z < 0.0, [turned, after])
	await _seconds(1.0)

	# ジャンプの2つ目にホイールの上を割り当てると、1目盛りで1回跳ぶ。
	var up: InputEventMouseButton = InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_WHEEL_UP
	up.pressed = true
	UserSettings.bind(&"jump_alt", up)
	await _place(FAR + Vector3(0, 0.05, 0))
	var start_y: float = _player.global_position.y
	Input.parse_input_event(up)
	var up_released: InputEventMouseButton = up.duplicate() as InputEventMouseButton
	up_released.pressed = false
	Input.parse_input_event(up_released)
	await _seconds(0.25)
	_check("ジャンプの2つ目のホイールで跳ぶ", _player.global_position.y > start_y + 0.5, _player.global_position.y - start_y)
	var jump_input: PlayerInput = PlayerInput.new()
	jump_input.jump_pulse = true
	jump_input.read_local()
	var pulsed: bool = jump_input.jump_pressed
	jump_input.read_local()
	_check("ホイールの1目盛りで、1回だけジャンプを押したことになる", pulsed and not jump_input.jump_pressed, pulsed)
	await _seconds(1.0)
	floor_box.queue_free()
	UserSettings.reset_to_defaults()
	_check("初期設定に戻すと、前進 (2つ目) は割り当てなしに戻る", UserSettings.event_of(&"move_forward_alt") == null, UserSettings.event_of(&"move_forward_alt"))
	await _seconds(0.1)


## 1人用の敵の立体の体: 頭の絵は当たり判定の頭と重なり、予備動作は大きな構えで見せる。
func _test_enemy_model() -> void:
	await _place(Vector3(0, 0.05, 6))
	var guard: Enemy = _spawn_enemy(Vector3(-1, 0, 2))
	var thug: Enemy = _spawn_enemy(Vector3(1, 0, 2), "res://scenes/melee_enemy.tscn")
	for enemy: Enemy in [guard, thug]:
		enemy.set_physics_process(false)
	await _seconds(0.3)
	for enemy: Enemy in [guard, thug]:
		var model: EnemyModel = enemy.get_node("Model") as EnemyModel
		var head: Hitbox = enemy.get_node("Head") as Hitbox
		_check("%s: 頭の絵は当たり判定の頭と重なる" % enemy.name, model.head_center().distance_to(head.global_position) < 0.08, [model.head_center(), head.global_position])
		enemy.brain._enter(EnemyBrain.State.WINDUP, enemy.settings.windup_time * 0.4)
	await _seconds(0.2)
	var guard_pose: BodyPose = (guard.get_node("Model") as EnemyModel).pose
	var thug_pose: BodyPose = (thug.get_node("Model") as EnemyModel).pose
	_check("撃つ敵は予備動作で、銃の付いた腕を前へ構える", guard_pose.hands[0].z < -0.4, guard_pose.hands[0])
	_check("殴る敵は予備動作で、機械の腕を頭の上へ振り上げる", thug_pose.hands[0].y > 0.3, thug_pose.hands[0])
	await _clear_enemy(guard)
	await _clear_enemy(thug)


## 音楽: 戦っている間は戦闘の曲。戦いが終わっても少し待ってから探索の曲に戻る。
func _test_music_mood() -> void:
	var settings: MusicSettings = load("res://config/music_settings.tres") as MusicSettings
	var mood: MusicMood = MusicMood.new(settings.combat_hold_time)
	_check("音楽: 最初は探索の曲", not mood.combat, mood.combat)
	_check("音楽: 戦い始めると戦闘の曲に変わる", mood.advance(0.1, true) and mood.combat, mood.combat)
	mood.advance(settings.combat_hold_time * 0.5, false)
	_check("音楽: 戦いが終わってすぐは戦闘の曲のまま", mood.combat, mood.combat)
	_check("音楽: しばらくたつと探索の曲に戻る", mood.advance(settings.combat_hold_time, false) and not mood.combat, mood.combat)
	var loops: bool = true
	var lengths: Array[float] = []
	for stream: AudioStream in [settings.explore, settings.combat, settings.title]:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		loops = loops and wav != null and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
		lengths.append(stream.get_length())
	_check("音楽: 3曲 (探索、戦闘、タイトル) とも繰り返す", loops, lengths)
	_check("音楽: どの曲も約1分ある (部分を順に流す)", lengths.all(func(length: float) -> bool: return length > 50.0 and length < 70.0), lengths)


## 効果音はすべて効果音の通り道 (SFX) を通す。音量の設定が効くようにするため。
func _test_sound_buses() -> void:
	var missing: Array[String] = []
	var folders: Array[String] = ["res://scenes"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub: String in DirAccess.get_directories_at(folder):
			folders.append(folder + "/" + sub)
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".tscn"):
				continue
			var text: String = FileAccess.get_file_as_string(folder + "/" + file)
			for block: String in text.split("\n[node "):
				if block.contains("type=\"AudioStreamPlayer") and not block.contains("bus = &\"SFX\""):
					missing.append(file + ": " + block.get_slice("\"", 1))
	_check("場面に置いた効果音は、すべて効果音の通り道を通る", missing.is_empty(), missing)


## マップの一覧で、名前の翻訳キーが name_key の番号。
func _map_index(name_key: String) -> int:
	var versus: VersusSettings = load("res://config/versus_settings.tres") as VersusSettings
	for index: int in versus.maps.size():
		if versus.maps[index].name_key == name_key:
			return index
	return -1


## どのマップでも試合ができる: 選んだマップが読み込まれ、復活地点と床の銃がそのマップのものになり、ボットが歩ける。
func _test_versus_maps() -> void:
	var versus: VersusSettings = load("res://config/versus_settings.tres") as VersusSettings
	_check("対戦のマップは3枚ある (屋台通り、雨の屋上、試験場)", versus.maps.size() == 3 and _map_index("MAP_ALLEY") >= 0 and _map_index("MAP_ROOFTOP") >= 0, versus.maps.size())
	for index: int in versus.maps.size():
		var info: VersusMapInfo = versus.maps[index]
		VersusMain.next_mode = VersusMain.Mode.OFFLINE
		VersusMain.next_map = index
		VersusMain.next_bot_count = 3
		change_scene_to_file(Title.VERSUS_SCENE_PATH)
		await _seconds(0.3)
		var main: VersusMain = _versus_main()
		var map: Node = main.get_node("World/Map")
		_check("%s: 選んだマップで試合が始まる" % info.name_key, main.map_index == index and map.scene_file_path == info.scene.resource_path and main.players.size() == 4, [main.map_index, map.scene_file_path])
		var spawns: int = 0
		for marker: Node in get_nodes_in_group("spawn_points"):
			spawns += 1 if map.is_ancestor_of(marker) else 0
		var guns_ok: bool = main._guns.size() >= 4
		for gun: GunPickup in main._guns.values():
			guns_ok = guns_ok and map.is_ancestor_of(gun)
		_check("%s: 復活地点は16か所、床の銃はそのマップのもの" % info.name_key, spawns == 16 and guns_ok, [spawns, main._guns.size()])
		var has_lmg: bool = main._guns.values().any(func(gun: GunPickup) -> bool: return gun.gun.name_key == "WEAPON_LMG")
		_check("%s: 軽機関銃が置いてある" % info.name_key, has_lmg, main._guns.size())
		var layout: MapLayout = main._hud.minimap.layout
		var on_floor: bool = layout != null
		var wrong: Array = []
		var placed: Array[Node3D] = []
		for marker: Node in get_nodes_in_group("spawn_points"):
			if map.is_ancestor_of(marker):
				placed.append(marker as Node3D)
		for gun: GunPickup in main._guns.values():
			placed.append(gun)
		for node: Node3D in placed:
			var spot: Vector3 = node.global_position
			if layout and layout.cell_kind(layout.cell_of(Vector2(spot.x, spot.z)), spot.y) != MapLayout.Cell.FLOOR:
				on_floor = false
				wrong.append(node.name)
		_check("%s: ミニマップの形で、復活地点と床の銃は床の上にある" % info.name_key, on_floor, wrong)
		var preview: Vector2 = MapPreview.overview_texture(info).get_size()
		_check("%s: マップ選びの絵は欄に収まる" % info.name_key, preview.x <= MapPreview.SIZE.x and preview.y <= MapPreview.SIZE.y and preview.x >= 30.0, preview)
		var starts: Array[Vector3] = []
		for player: Player in main.players:
			starts.append(player.global_position)
		await _seconds(4.0)
		var moved: int = 0
		var fell: bool = false
		for slot: int in main.players.size():
			var player: Player = main.players[slot]
			fell = fell or player.global_position.y < -1.0
			if not player.local and player.global_position.distance_to(starts[slot]) > 2.0:
				moved += 1
		_check("%s: ボットが歩き回り、誰も落ちない" % info.name_key, moved >= 2 and not fell, [moved, fell])
	VersusMain.next_mode = VersusMain.Mode.OFFLINE
	Title.go_to(self)
	await _seconds(0.3)


## 熱で撃つ銃 (レーザー): 弾を使わず熱が溜まり、熱くなりすぎると冷めきるまで撃てない。
func _test_heat_state() -> void:
	var laser: WeaponSettings = load("res://config/weapons/laser.tres") as WeaponSettings
	var state: WeaponState = WeaponState.new(laser)
	var step: float = 1.0 / 60.0
	var shots: int = 0
	var ticks: int = 0
	while not state.overheated and ticks < 600:
		if state.advance(step, true) == WeaponState.FireResult.FIRED:
			shots += 1
		ticks += 1
	var expected: int = ceili(1.0 / laser.heat_per_shot - 0.0001)
	_check("レーザー: 撃ち続けると、決まった数で熱くなりすぎる", state.overheated and shots == expected, [shots, expected])
	_check("レーザー: 弾は減らず、リロードもできない", state.ammo == laser.magazine_size and not state.start_reload(), state.ammo)
	var blocked: bool = true
	var waited: float = 0.0
	var fired_when_cool: bool = false
	while state.overheated and waited < 10.0:
		var result: WeaponState.FireResult = state.advance(step, true)
		waited += step
		if state.overheated:
			blocked = blocked and result != WeaponState.FireResult.FIRED
		else:
			fired_when_cool = result == WeaponState.FireResult.FIRED
	var lockout: float = 1.0 / laser.overheat_cool_per_second
	_check("レーザー: 熱くなりすぎると、冷めきるまで撃てない", blocked and absf(waited - lockout) < 0.1, [waited, lockout])
	_check("レーザー: 冷めきると、すぐまた撃てる", fired_when_cool and is_equal_approx(state.heat, laser.heat_per_shot), state.heat)
	# 少し撃ってやめると、間を置いてから冷める。
	var before: float = state.heat
	state.advance(laser.heat_cool_delay * 0.5, false)
	var held_heat: float = state.heat
	state.advance(laser.heat_cool_delay + 0.5, false)
	_check("レーザー: 撃つのをやめると、少し間を置いてから冷める", is_equal_approx(held_heat, before) and state.heat < before, [before, held_heat, state.heat])


## 跳ね返る弾の道筋: 壁で鏡のように跳ね返り、体に当たると止まり、届く距離は道のりの合計。
func _test_bounce_trace() -> void:
	# x = 3 の壁だけがある世界。体は z < -1 の所に立っている (x = 0 の線)。
	var body: Object = RefCounted.new()
	var wall: Object = RefCounted.new()
	var resolve: Callable = func(from: Vector3, to: Vector3, _bounced: bool) -> Dictionary:
		var direction: Vector3 = to - from
		if from.x < 2.99 and to.x >= 3.0:
			var t: float = (3.0 - from.x) / direction.x
			return {"collider": wall, "position": from + direction * t, "normal": Vector3(-1, 0, 0)}
		if absf(from.x) > 0.01 and signf(from.x) != signf(to.x):
			var t: float = -from.x / direction.x
			var at: Vector3 = from + direction * t
			if at.z < -1.0:
				return {"collider": body, "position": at, "normal": -direction.normalized()}
		return {}
	var is_body: Callable = func(collider: Object) -> bool: return collider == body
	var aim: Vector3 = Vector3(3, 0, -4).normalized()
	var path: Array[Dictionary] = Ballistics.trace(resolve, Vector3(0, 0, 6), aim, 50.0, 3, is_body)
	var bounced: Vector3 = (path[1]["to"] - path[1]["from"]).normalized() if path.size() > 1 else Vector3.ZERO
	_check("跳ね返り: 壁で鏡のように向きが変わる", path.size() == 2 and bounced.is_equal_approx(Vector3(-3, 0, -4).normalized()), bounced)
	_check("跳ね返り: 体に当たると止まり、道のりは跳ね返る前と後の合計", path[1]["hit"].get("collider") == body and absf(path[1]["distance"] - 10.0) < 0.05, path[1]["distance"])
	var none: Array[Dictionary] = Ballistics.trace(resolve, Vector3(0, 0, 6), aim, 50.0, 0, is_body)
	_check("跳ね返らない銃は、壁で止まる", none.size() == 1 and none[0]["hit"].get("collider") == wall, none.size())
	var short: Array[Dictionary] = Ballistics.trace(resolve, Vector3(0, 0, 6), aim, 7.0, 3, is_body)
	_check("跳ね返った後も、届く距離までしか飛ばない", short.size() == 2 and short[1]["hit"].is_empty() and absf(short[1]["distance"] - 7.0) < 0.01, short.size())


## 未来の銃を実際に撃つ: 跳ね返る弾は壁の向こうの相手に当たり、レーザーは光の筋を出して熱くなる。
func _test_future_guns() -> void:
	await _place(Vector3(4, 0.05, 8))
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.4, 4, 11)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(3.2, 2, 1.5)
	root.add_child(wall)
	var cover: StaticBody3D = wall.duplicate() as StaticBody3D
	(cover.get_child(0) as CollisionShape3D).shape = BoxShape3D.new()
	((cover.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(1.6, 4, 0.3)
	cover.position = Vector3(0, 2, 2)
	root.add_child(cover)
	var me: Player = _spawn_versus(Vector3(0, 0.05, 6), false)
	var target: Player = _spawn_versus(Vector3(0, 0.05, -2), false)
	await _seconds(0.3)
	var ricochet: WeaponSettings = load("res://config/weapons/ricochet.tres") as WeaponSettings
	me.weapon.take(ricochet, 12)
	await _seconds(ricochet.draw_time + 0.1)
	# 壁の、自分と相手の真ん中の高さを狙う。直接は遮られて見えない。
	var mid: Vector3 = Vector3(3.0, (me.eye_position().y + target.body_center().y) * 0.5, 2.0)
	var aim: Vector3 = me.eye_position().direction_to(mid)
	me.yaw = atan2(-aim.x, -aim.z)
	me.pitch = asin(aim.y)
	var direct: Dictionary = me.weapon.cast(me.eye_position(), target.body_center(), Player.WORLD_MASK)
	await _seconds(0.1)
	me.input.shoot_pressed = true
	await _seconds(0.2)
	_check("跳ね返る弾: 遮られた相手に、壁で跳ね返って当たる", not direct.is_empty() and target.health == target.max_health - ricochet.damage, [direct.is_empty(), target.health])
	var beams: int = me.weapon.find_children("*", "Beam", false, false).size()
	_check("跳ね返る弾: 跳ね返った区間ごとに光の筋が出る", beams == 2, beams)
	# レーザー: 押し続けると熱くなりすぎて止まり、弾は減らない。
	var laser: WeaponSettings = load("res://config/weapons/laser.tres") as WeaponSettings
	me.weapon.swap(laser, 0)
	await _seconds(laser.draw_time + 0.1)
	cover.queue_free()
	target.respawn(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -2)), 16)
	await _seconds(0.1)
	_aim_at(me, target.body_center())
	me.yaw = 0.0
	me.input.shoot_held = true
	await _seconds(0.15)
	var beam_seen: bool = me.weapon.find_children("*", "Beam", false, false).size() > 0
	await _seconds(2.0)
	var state: WeaponState = me.weapon.state
	var hp_after: int = target.health
	var fired_count: int = state.shots_fired
	_check("レーザー: 当たり、光の筋が出て、撃ち続けると熱くなりすぎる", beam_seen and hp_after < target.max_health and state.overheated and state.ammo == laser.magazine_size, [beam_seen, hp_after, state.overheated])
	await _seconds(0.3)
	_check("レーザー: 熱くなりすぎている間は、押していても撃てない", state.shots_fired == fired_count and state.overheated, [fired_count, state.shots_fired])
	me.input.shoot_held = false
	for node: Node in [me, target, wall]:
		node.queue_free()
	await _seconds(0.2)


## タイトルの背景のネオン: ふだんは点いていて、ときどき短く消える。窓も時間で点いたり消えたりする。
func _test_backdrop_neon() -> void:
	var on: int = 0
	var flips: int = 0
	var last: bool = true
	for i: int in 800:
		var lit: bool = TitleBackdrop.neon_on(3, i / 8.0)
		on += 1 if lit else 0
		flips += 1 if lit != last else 0
		last = lit
	_check("背景のネオンは、ほとんど点いていて、ときどき消える", on > 700 and on < 790 and flips > 10, [on, flips])
	var changed: bool = false
	for i: int in 40:
		changed = changed or TitleBackdrop.window_on(5, i * 3.0) != TitleBackdrop.window_on(5, 0.0)
	_check("背景の窓は、時間で点いたり消えたりする", changed and TitleBackdrop.neon_on(3, 1.0) == TitleBackdrop.neon_on(3, 1.0), changed)


## 回転する刃の銃: 押し続けると刃が回り、連射が速くなる。離すと止まる。
func _test_spin_state() -> void:
	var cutter: WeaponSettings = load("res://config/weapons/cutter.tres") as WeaponSettings
	var state: WeaponState = WeaponState.new(cutter)
	state.reserve = 999
	var step: float = 1.0 / 60.0
	var early: int = 0
	var late: int = 0
	for tick: int in 120:
		if state.advance(step, true) == WeaponState.FireResult.FIRED:
			if tick < 30:
				early += 1
			elif tick >= 90:
				late += 1
	_check("刃の銃: 回り始めは遅く、回りきると速く撃てる", early * 2 <= late and is_equal_approx(state.spin, 1.0), [early, late, state.spin])
	_check("刃の銃: 回りきった速さは、決めた連射の速さ", absf(late - cutter.shots_per_second * 0.5) <= 1.0, late)
	for tick: int in ceili(cutter.spin_down_time * 60.0) + 1:
		state.advance(step, false)
	_check("刃の銃: 離すと刃が止まる", is_zero_approx(state.spin), state.spin)
	var handgun: WeaponState = WeaponState.new(load("res://config/weapons/handgun.tres") as WeaponSettings)
	_check("刃のない銃は、連射の速さが変わらない", is_equal_approx(handgun.fire_rate(), 5.0), handgun.fire_rate())


## マップを上から見た形: 床、低い物、壁を、足の高さから見て分ける。
func _test_map_layout() -> void:
	var map: Node3D = Node3D.new()
	var parts: Array[Array] = [
		[Vector3(0, -0.25, 0), Vector3(10, 0.5, 10)],
		[Vector3(3, 1.5, 0), Vector3(1, 3, 10)],
		[Vector3(-2, 0.2, 0), Vector3(1, 0.4, 1)],
	]
	var group: Node3D = Node3D.new()
	group.position = Vector3(0, 0, 1)
	map.add_child(group)
	for part: Array in parts:
		var box: CSGBox3D = CSGBox3D.new()
		box.position = part[0] - group.position
		box.size = part[1]
		box.use_collision = true
		group.add_child(box)
	var ghost: CSGBox3D = CSGBox3D.new()
	ghost.position = Vector3(-4, 1, -4)
	ghost.size = Vector3(1, 2, 1)
	map.add_child(ghost)
	var layout: MapLayout = MapLayout.from_scene(map)
	var at: Callable = func(x: float, z: float) -> Vector2i: return layout.cell_of(Vector2(x, z))
	_check("上から見た形: 床、壁、低い物を分ける", layout.cell_kind(at.call(0.2, 0.2), 0.0) == MapLayout.Cell.FLOOR and layout.cell_kind(at.call(3.0, 0.2), 0.0) == MapLayout.Cell.WALL and layout.cell_kind(at.call(-2.0, 0.2), 0.0) == MapLayout.Cell.LOW, [layout.cell_kind(at.call(0.2, 0.2), 0.0), layout.cell_kind(at.call(3.0, 0.2), 0.0), layout.cell_kind(at.call(-2.0, 0.2), 0.0)])
	_check("上から見た形: 当たりのない物は描かない", layout.cell_kind(at.call(-4.0, -4.0), 0.0) == MapLayout.Cell.FLOOR, layout.cell_kind(at.call(-4.0, -4.0), 0.0))
	_check("上から見た形: 壁の上に立つと、壁の上が床で、下の床は下の階", layout.cell_kind(at.call(3.0, 0.2), 3.0) == MapLayout.Cell.FLOOR and layout.cell_kind(at.call(0.2, 0.2), 3.0) == MapLayout.Cell.EMPTY, layout.cell_kind(at.call(0.2, 0.2), 3.0))
	var picture: Image = layout.overview()
	var wall_pixel: Vector2i = at.call(3.0, 0.2)
	_check("全体の絵: 10m 四方を 0.5m のます目で描き、高い物ほど明るい", picture.get_size() == Vector2i(20, 20) and picture.get_pixelv(wall_pixel).is_equal_approx(MapLayout.COLOR_MID) and picture.get_pixelv(at.call(0.2, 0.2)).is_equal_approx(MapLayout.COLOR_FLOOR), [picture.get_size(), picture.get_pixelv(wall_pixel)])
	map.free()


## 反動: 撃ち続けると照準が上がり、左右にもぶれる。跳ね上がった分の一部は戻る。
func _test_recoil() -> void:
	await _place(Vector3(4, 0.05, 8))
	var me: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	await _seconds(0.3)
	var rifle: WeaponSettings = load("res://config/weapons/rifle.tres") as WeaponSettings
	me.weapon.take(rifle, 60)
	await _seconds(rifle.draw_time + 0.1)
	me.pitch = 0.0
	me.yaw = 0.0
	var before: int = me.weapon.state.shots_fired
	me.input.shoot_held = true
	await _seconds(0.8)
	me.input.shoot_held = false
	var shots: int = me.weapon.state.shots_fired - before
	var expected: float = deg_to_rad(rifle.recoil_angle * rifle.recoil_climb) * shots
	_check("反動: 撃ち続けると、戻らない分だけ照準が上がっていく", shots >= 6 and absf(me.pitch - expected) < 0.001, [shots, rad_to_deg(me.pitch), rad_to_deg(expected)])
	_check("反動: 左右にもぶれる", not is_zero_approx(me.yaw), me.yaw)
	await _seconds(1.0)
	_check("反動: 跳ね上がった分のうち、戻る分は戻る", absf(me.aim_pitch() - me.pitch) < 0.001, rad_to_deg(me.aim_pitch() - me.pitch))
	var right: float = 0.0
	for shot: int in 200:
		right += Weapon.recoil_side(rifle, shot)
	_check("反動: 左右のぶれは撃った数で決まり、偏りの向きへ流れる", Weapon.recoil_side(rifle, 7) == Weapon.recoil_side(rifle, 7) and right > 0.0, right)
	me.queue_free()
	await _seconds(0.1)


## 跳ね返る弾は撃った本人にも当たる。跳ね返った所で音が鳴る。
func _test_bounce_self() -> void:
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(4, 4, 0.4)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(-4, 2, 5)
	root.add_child(wall)
	var me: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	await _seconds(0.3)
	var ricochet: WeaponSettings = load("res://config/weapons/ricochet.tres") as WeaponSettings
	me.weapon.take(ricochet, 12)
	await _seconds(ricochet.draw_time + 0.1)
	me.protected_left = 0.0
	me.yaw = 0.0
	me.pitch = 0.0
	var landed: Array = []
	me.weapon.shot_landed.connect(func(damaged: bool, _downed: bool, _weak: bool) -> void: landed.append(damaged))
	me.input.shoot_pressed = true
	await _seconds(0.05)
	var sounds: int = 0
	for node: Node in me.weapon.get_children():
		var player: AudioStreamPlayer3D = node as AudioStreamPlayer3D
		sounds += 1 if player and player.stream == ricochet.bounce_sound else 0
	_check("跳ね返る弾: 壁で跳ね返って、撃った本人に当たる", me.health < me.max_health, me.health)
	_check("跳ね返る弾: 自分に当たったときは、当てた印を出さない", landed == [false], landed)
	_check("跳ね返る弾: 跳ね返った所で音が鳴る", sounds == 1, sounds)
	for node: Node in [me, wall]:
		node.queue_free()
	await _seconds(0.1)


## ミニマップ: 自分が真ん中、向いている向きが上、右が右。
func _test_minimap() -> void:
	var me: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	await _seconds(0.2)
	var minimap: Minimap = Minimap.new()
	minimap.size = Vector2(48, 48)
	minimap.player = me
	root.add_child(minimap)
	var ok: bool = true
	var seen: Array = []
	for yaw: float in [0.0, 1.0, -2.0, 3.0]:
		me.yaw = yaw
		var here: Vector3 = me.global_position
		var ahead: Vector3 = here + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 5.0
		var right: Vector3 = here + Vector3.RIGHT.rotated(Vector3.UP, yaw) * 5.0
		var center: Vector2 = minimap.to_map(Vector2(here.x, here.z))
		var up: Vector2 = minimap.to_map(Vector2(ahead.x, ahead.z))
		var side: Vector2 = minimap.to_map(Vector2(right.x, right.z))
		seen.append([center, up, side])
		ok = ok and center.is_equal_approx(Vector2(24, 24)) and up.is_equal_approx(Vector2(24, 14)) and side.is_equal_approx(Vector2(34, 24))
	_check("ミニマップ: 自分が真ん中で、前が上、右が右", ok, seen)
	me.yaw = 0.0
	var gun: GunPickup = (load("res://scenes/gun_pickup.tscn") as PackedScene).instantiate() as GunPickup
	gun.gun = load("res://config/weapons/cutter.tres") as WeaponSettings
	root.add_child(gun)
	gun.global_position = me.global_position + Vector3(0, 0, -5)
	var found: Callable = func() -> Array:
		for mark: Array in minimap.gun_marks():
			if (mark[0] as Vector2).is_equal_approx(Vector2(24, 14)):
				return mark
		return []
	var shown: Array = found.call()
	gun.global_position.y += 3.0
	var upstairs: Array = found.call()
	gun.take(false)
	_check("ミニマップ: 拾える銃を出し、違う階の銃は暗く、拾われた銃は消す", shown.size() == 2 and shown[1] and upstairs.size() == 2 and not upstairs[1] and found.call().is_empty(), [shown, upstairs])
	gun.queue_free()
	# 撃った向きと撃たれた向き: 世界の向きのまま残り、自分が回れば一緒に回る。決めた時間で消える。
	var other: Player = _spawn_versus(Vector3(0, 0.05, 8), false)
	await _seconds(0.1)
	var attacks: Array = []
	me.attacked.connect(func(source: Node3D) -> void:
		attacks.append(source)
		minimap.show_hurt(Vector2(source.global_position.x, source.global_position.z))
	)
	me.yaw = 0.0
	minimap.shot_time = 0.3
	minimap.shot_length = 5.0
	minimap.hurt_time = 0.6
	minimap.show_shot()
	me.take_damage(1, other)
	me.take_damage(1, me)
	var shot_before: Array[Vector2] = minimap.shot_mark()
	var hurt_before: Array[Array] = minimap.hurt_marks()
	me.yaw = PI / 2.0
	var shot_turned: Array[Vector2] = minimap.shot_mark()
	var hurt_turned: Array[Array] = minimap.hurt_marks()
	var shot_ok: bool = shot_before.size() == 2 and shot_before[0].is_equal_approx(Vector2(24, 21)) and shot_before[1].is_equal_approx(Vector2(24, 11)) and shot_turned.size() == 2 and shot_turned[1].is_equal_approx(Vector2(37, 24))
	_check("ミニマップ: 撃った向きに短い線を出し、自分が回ると線も回る", shot_ok, [shot_before, shot_turned])
	# 相手は右にいる (着地で少しずれるので、向きは大まかに比べる)。90度左を向くと、後ろ (下) になる。
	var toward: Callable = func(marks: Array[Array], expected: Vector2) -> bool:
		return marks.size() == 1 and ((marks[0][0] as Vector2) - Vector2(24, 24)).normalized().dot(expected) > 0.95 and is_equal_approx((marks[0][0] as Vector2).distance_to(Vector2(24, 24)), Minimap.HURT_INNER)
	var hurt_ok: bool = toward.call(hurt_before, Vector2.RIGHT) and toward.call(hurt_turned, Vector2.DOWN)
	_check("ミニマップ: 撃たれた向きに印を出す (自分の弾では出さない)", hurt_ok and attacks == [other], [hurt_before, hurt_turned, attacks])
	await _seconds(0.4)
	var shot_gone: bool = minimap.shot_mark().is_empty() and minimap.hurt_marks().size() == 1
	await _seconds(0.3)
	_check("ミニマップ: 撃った線と撃たれた印は、決めた時間で消える", shot_gone and minimap.hurt_marks().is_empty(), [shot_gone, minimap.hurt_marks()])
	for node: Node in [me, other, minimap]:
		node.queue_free()
	await _seconds(0.1)


## 刃の回る音: 押している間は途切れずに鳴り、回るほど高くなる。離して刃が止まると消える。
## 参加者の画面の他の人は、届いた撃った知らせが続く間だけ鳴る。
func _test_spin_sound() -> void:
	var me: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	var other: Player = _spawn_versus(Vector3(4, 0.05, 8), false)
	await _seconds(0.3)
	var cutter: WeaponSettings = load("res://config/weapons/cutter.tres") as WeaponSettings
	me.weapon.take(cutter, 60)
	await _seconds(cutter.draw_time + 0.1)
	me.input.shoot_held = true
	await _seconds(0.2)
	var early: float = me.weapon._spin_sound_3d.pitch_scale
	await _seconds(cutter.spin_up_time)
	var sound: AudioStreamPlayer3D = me.weapon._spin_sound_3d
	_check("刃の音: 押している間は鳴り、回るほど高くなる", sound.playing and sound.stream == cutter.spin_sound and early < sound.pitch_scale and is_equal_approx(sound.pitch_scale, 1.0), [sound.playing, early, sound.pitch_scale])
	me.input.shoot_held = false
	await _seconds(cutter.spin_down_time + 0.2)
	_check("刃の音: 離して刃が止まると消える", not sound.playing, sound.playing)
	for i: int in 8:
		other.weapon.show_remote_fire(cutter)
		await _seconds(0.1)
	var remote: bool = other.weapon._spin_sound_3d.playing
	await _seconds(cutter.spin_down_time + 0.5)
	_check("刃の音: 他の人の刃は、撃った知らせが続く間だけ鳴る", remote and not other.weapon._spin_sound_3d.playing, [remote, other.weapon._spin_sound_3d.playing])
	for node: Node in [me, other]:
		node.queue_free()
	await _seconds(0.1)


## 対戦の技の状態: スキルは間隔をあけて使える。ULT は時間とダメージでたまり、効果の間はたまらない。効果は倍率を重ねる。
func _test_ability_state() -> void:
	var dash: AbilitySettings = load("res://config/abilities/runner_dash.tres") as AbilitySettings
	var overdrive: AbilitySettings = load("res://config/abilities/runner_overdrive.tres") as AbilitySettings
	var state: AbilityState = AbilityState.new(dash, overdrive)
	var described: String = dash.description()
	_check("技の説明文に、その技の数値が入る", described.contains(AbilitySettings.number_text(dash.dash_distance)) and not described.contains("{"), described)
	var missing: Array[String] = []
	for file: String in DirAccess.get_files_at("res://config/abilities"):
		var ability: AbilitySettings = load("res://config/abilities/" + file.trim_suffix(".remap")) as AbilitySettings
		if ability and (ability.description_key.is_empty() or ability.description() == ability.description_key or ability.description().contains("{")):
			missing.append(file)
	_check("どの技にも説明文がある", missing.is_empty(), missing)
	var first: bool = state.use(AbilityState.Slot.SKILL) == dash
	var blocked: bool = state.use(AbilityState.Slot.SKILL) == null
	state.advance(dash.cooldown + 0.01, true)
	_check("技: スキルは使うと、決めた時間たつまで使えない", first and blocked and state.can_use(AbilityState.Slot.SKILL), state.skill_left)
	state.advance(overdrive.charge_time * 0.5, true)
	var by_time: float = state.ult_charge
	state.advance(10.0, false)
	var while_down: float = state.ult_charge
	state.add_damage(overdrive.charge_damage * 0.5)
	_check("技: ULT は時間とダメージでたまり、倒れている間は時間ではたまらない", is_equal_approx(by_time, (dash.cooldown + 0.01) / overdrive.charge_time + 0.5) and is_equal_approx(while_down, by_time) and state.can_use(AbilityState.Slot.ULT), [by_time, while_down, state.ult_charge])
	state.use(AbilityState.Slot.ULT)
	state.add_damage(500.0)
	state.advance(1.0, true)
	_check("技: ULT の効果の間は倍率がかかり、ULT はたまらない", state.ult_charge == 0.0 and is_equal_approx(state.speed_multiplier(), overdrive.speed_multiplier) and is_equal_approx(state.reload_time_multiplier(), overdrive.reload_time_multiplier), [state.ult_charge, state.speed_multiplier()])
	state.advance(overdrive.duration, true)
	_check("技: 効果は決めた時間で切れる", not state.is_active(AbilityState.Slot.ULT) and state.speed_multiplier() == 1.0 and state.ult_charge > 0.0, state.ult_charge)
	var scan: AbilityState = AbilityState.new(load("res://config/abilities/glitch_pulse.tres"), load("res://config/abilities/glitch_scan.tres"))
	scan.use(AbilityState.Slot.SKILL)
	var near: float = scan.reveal_radius()
	scan.ult_charge = 1.0
	scan.use(AbilityState.Slot.ULT)
	var everywhere: float = scan.reveal_radius()
	scan.end_effects()
	_check("技: 探知は範囲を、全域スキャンはマップ全体を映す。倒れると効果は消える", near == 20.0 and everywhere < 0.0 and scan.reveal_radius() == 0.0, [near, everywhere])
	# 通信: 手元で先に使った分は、部屋の知らせが追いつくまで残す。部屋が断ったら、しばらくして部屋の値に戻す。
	var mine: AbilityState = AbilityState.new(dash, overdrive)
	mine.use(AbilityState.Slot.SKILL)
	var fresh: Array[AbilityState.Slot] = mine.apply_packed([0.0, 0.2, 0, 0, 0.0, 0.0])
	var kept: bool = mine.skill_left > 0.0 and is_equal_approx(mine.ult_charge, 0.2)
	mine.advance(AbilityState.PREDICTION_GRACE + 0.1, true)
	mine.apply_packed([0.0, 0.2, 0, 0, 0.0, 0.0])
	var other: AbilityState = AbilityState.new(dash, overdrive)
	var seen: Array[AbilityState.Slot] = other.apply_packed([5.0, 0.0, 1, 0, 0.0, 0.0])
	_check("技: 通信で、手元の先行を残し、断られたら戻し、他の人の新しい使用を見分ける", kept and fresh.is_empty() and mine.skill_left == 0.0 and seen == [AbilityState.Slot.SKILL] and other.skill_left == 5.0, [kept, mine.skill_left, seen])
	var input: PlayerInput = PlayerInput.new()
	input.skill_pressed = true
	input.ult_pressed = true
	var copy: PlayerInput = PlayerInput.new()
	NetInput.apply(NetInput.encode(1, input, 0.0, 0.0, 0.0), copy)
	_check("技: スキルと ULT を押したことは、通信の入力で届く", copy.skill_pressed and copy.ult_pressed, [copy.skill_pressed, copy.ult_pressed])


## 体に技を持たせる (試合の画面と同じく、体の子に AbilityUser を置く)。
func _give_abilities(player: Player, character_file: String) -> AbilityUser:
	var character: CharacterSettings = load("res://config/characters/%s.tres" % character_file) as CharacterSettings
	var user: AbilityUser = AbilityUser.new(character.skill, character.ult)
	user.name = "Abilities"
	player.add_child(user)
	return user


## 対戦の技を、試合と同じ体で使う。
func _test_abilities() -> void:
	# ランナー: ダッシュで前へ素早く進む。全力疾走で速くなる。
	var runner: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	_give_abilities(runner, "runner")
	await _seconds(0.3)
	var start: Vector3 = runner.global_position
	runner.yaw = 0.0
	runner.input.skill_pressed = true
	await _seconds(0.4)
	var dashed: float = Vector2(runner.global_position.x - start.x, runner.global_position.z - start.z).length()
	_check("技: ダッシュで約6m 進む", dashed > 5.0 and dashed < 7.0 and runner.abilities.skill_left > 0.0, dashed)
	runner.queue_free()

	# ブルーザー: 突進で前の相手に当たると、威力を与えて押し飛ばす。装甲で受けるダメージが半分。
	var bruiser: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	var bruiser_user: AbilityUser = _give_abilities(bruiser, "bruiser")
	var target: Player = _spawn_versus(Vector3(-4, 0.05, 5), false)
	await _seconds(0.3)
	var landed: Array[bool] = []
	bruiser_user.landed.connect(func(downed: bool) -> void: landed.append(downed))
	var target_before: Vector3 = target.global_position
	bruiser.yaw = 0.0
	bruiser.input.skill_pressed = true
	await _seconds(0.5)
	var ram: AbilitySettings = bruiser.abilities.skill
	_check("技: 突進で前の相手に当たり、威力を与えて押し飛ばす", target.health == target.max_health - ram.hit_damage and landed == [false] and target.global_position.distance_to(target_before) > 0.3, [target.health, landed, target.global_position])
	_check("技: 相手に与えたダメージで ULT がたまる", bruiser.abilities.ult_charge >= float(ram.hit_damage) / bruiser.abilities.ult.charge_damage, bruiser.abilities.ult_charge)
	bruiser.abilities.ult_charge = 1.0
	bruiser.input.ult_pressed = true
	await physics_frame
	await physics_frame
	var health_before: int = bruiser.health
	bruiser.take_damage(40, target)
	_check("技: 装甲の間は、受けるダメージが半分", health_before - bruiser.health == 20, health_before - bruiser.health)
	for node: Node in [bruiser, target]:
		node.queue_free()

	# メディック: 回復注射で体力が戻り、全身修復で満タンになって、さらに続けて回復する。
	var medic: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	_give_abilities(medic, "medic")
	await _seconds(0.2)
	medic.health = 30
	medic.input.skill_pressed = true
	await _seconds(0.1)
	var after_stim: int = medic.health
	medic.health = 20
	medic.abilities.ult_charge = 1.0
	medic.input.ult_pressed = true
	await _seconds(0.1)
	var after_repair: int = medic.health
	medic.health = 50
	await _seconds(1.0)
	_check("技: 回復注射で戻り、全身修復で満タンになり、続けて回復する", after_stim == 30 + medic.abilities.skill.heal_amount and after_repair == medic.max_health and medic.health >= 50 + 25, [after_stim, after_repair, medic.health])
	medic.queue_free()

	# バイパー: 抜刀で銃をしまい、殴る威力と届く距離が上がる。
	var viper: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	_give_abilities(viper, "viper")
	var dummy: Player = _spawn_versus(Vector3(-4, 0.05, 5.9), false)
	await _seconds(0.3)
	viper.yaw = 0.0
	viper.pitch = atan2(1.0 - 1.6, 2.1)
	viper.abilities.ult_charge = 1.0
	viper.input.ult_pressed = true
	await _seconds(0.4)
	var holstered: bool = viper.weapon.holstered
	viper.input.shoot_pressed = true
	await _seconds(0.3)
	var blade: AbilitySettings = viper.abilities.ult
	var punch: int = roundi(viper.weapon.fist_settings.punch_damage * blade.melee_damage_multiplier)
	_check("技: 抜刀で素手になり、2m 先まで強く斬れる", holstered and dummy.health == dummy.max_health - punch, [holstered, dummy.health, punch])
	var blade_sprite: Sprite2D = viper.weapon._sprite
	_check("技: 抜刀の間は、手元に刀の絵が出る", blade_sprite.texture == blade.blade_view and blade.blade_view != null and blade_sprite.hframes == Weapon.BLADE_FRAMES, blade_sprite.texture)
	await _seconds(0.25)
	viper.input.shoot_pressed = true
	await _seconds(0.08)
	_check("技: 刀を振る間は、振る絵に切り替わる", blade_sprite.frame >= 1, blade_sprite.frame)
	for node: Node in [viper, dummy]:
		node.queue_free()

	# アンドロイド: 防壁は弾を止める。砲台は置いた人以外の相手を撃つ。
	var android: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	var android_user: AbilityUser = _give_abilities(android, "android")
	var enemy: Player = _spawn_versus(Vector3(-4, 0.05, 0), false)
	await _seconds(0.3)
	android.yaw = 0.0
	var wall: AbilityWall = AbilityWall.new()
	wall.setup(AbilityDeployable.place_in_front(android, 1.5), android, android_user.state.skill, 0, true)
	root.add_child(wall)
	await physics_frame
	var through: Dictionary = android.weapon.cast(android.eye_position(), android.eye_position() + Vector3.FORWARD * 5.0, Player.WORLD_MASK)
	_check("技: 防壁は前に立ち、弾を止める", not through.is_empty() and absf(through["position"].z - (android.global_position.z - 1.5 + 0.15)) < 0.05, through.get("position"))
	var solid: DeployableSolid = through["collider"] as DeployableSolid
	_check("技: 置いた人の弾では、防壁の体力は減らない", solid != null and not solid.take_damage(500, android) and wall.health == wall.settings.deploy_health and wall.health > 0, wall.health)
	enemy.yaw = PI
	await _versus_shoot(enemy, 1.6, 6.0)
	var shot_damage: int = enemy.weapon.settings.damage
	_check("技: 相手の弾で、防壁の体力が減る", wall.health == wall.settings.deploy_health - shot_damage, [wall.health, shot_damage])
	_check("技: 体力がなくなると、防壁は壊れて消える", solid.take_damage(wall.health, enemy), wall.health)
	await physics_frame
	_check("技: 壊れた防壁は消える", not is_instance_valid(wall), is_instance_valid(wall))
	var turret: AbilityTurret = AbilityTurret.new()
	turret.setup(AbilityDeployable.place_in_front(android, 1.2), android, android_user.state.ult, 1, true)
	root.add_child(turret)
	await _seconds(1.0)
	_check("技: 砲台は近くの相手を撃ち、置いた人は撃たない", enemy.health < enemy.max_health and android.health == android.max_health and turret.find_target() == enemy, [enemy.health, android.health])
	await _seconds(android_user.state.ult.deploy_time)
	_check("技: 置いた物は決めた時間で消える", not is_instance_valid(turret), is_instance_valid(turret))
	enemy.queue_free()

	# グリッチ: 探知パルスの間は、範囲の中の相手がミニマップに出る。
	var glitch: Player = _spawn_versus(Vector3(-4, 0.05, 8), false)
	_give_abilities(glitch, "glitch")
	var near_enemy: Player = _spawn_versus(Vector3(4, 0.05, 8), false)
	var minimap: Minimap = Minimap.new()
	minimap.size = Vector2(48, 48)
	minimap.player = glitch
	root.add_child(minimap)
	await _seconds(0.2)
	var hidden: int = minimap.enemy_marks().size()
	glitch.input.skill_pressed = true
	await _seconds(0.1)
	var shown: int = minimap.enemy_marks().size()
	await _seconds(glitch.abilities.skill.duration)
	_check("技: 探知パルスの間だけ、相手がミニマップに出る", hidden == 0 and shown >= 1 and minimap.enemy_marks().is_empty(), [hidden, shown])

	# ボット: 体力が減ったメディックは回復注射を使う。撃ち合っていない間は探知を使う。
	var bot: Player = _spawn_versus(Vector3(4, 0.05, 4), true)
	_give_abilities(bot, "medic")
	await _seconds(0.2)
	var controller: BotController = bot.get_node("Bot") as BotController
	bot.health = 40
	var wants_heal: bool = controller.wants_ability(bot.abilities, AbilityState.Slot.SKILL, null)
	await _seconds(0.3)
	var scout: Player = _spawn_versus(Vector3(4, 0.05, 2), true)
	_give_abilities(scout, "glitch")
	await _seconds(0.1)
	var scout_controller: BotController = scout.get_node("Bot") as BotController
	var used_pulse: bool = scout.abilities.skill_uses > 0
	_check("技: ボットは体力が減ると回復注射を使い、落ち着いている間は探知を使う", wants_heal and bot.health > 40 and (used_pulse or scout_controller.brain.state == BotBrain.State.FIGHT), [wants_heal, bot.health, used_pulse])
	for node: Node in [android, glitch, near_enemy, minimap, bot, scout]:
		node.queue_free()
	await _seconds(0.1)
