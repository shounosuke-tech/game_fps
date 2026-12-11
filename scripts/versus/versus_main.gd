class_name VersusMain
extends Node
## 対戦の試合を進める。参加者 (人とボット) を出し、倒した記録、復活、終わりと結果を扱う。
## 遊び方は3つ。ボットと遊ぶ (通信なし)、部屋を立てる、部屋に入る。
## 部屋を立てた人 (部屋) がすべてを決める。部屋に入った人 (参加者) は入力を送り、届いた様子を映す。
## 参加者の自分の体だけは、入力したらすぐに動かし、部屋の計算とずれたら直す。

enum Mode { OFFLINE, HOST, CLIENT }
## CONNECTING: 部屋に入ろうとしている。LOBBY: 試合の開始を待っている。
## CLOSED: つながらなかった、または切れた。
enum Phase { CONNECTING, LOBBY, PLAYING, ENDED, CLOSED }
## DIRECT: 住所と番号で直接つなぐ (開発用)。STEAM: Steam の部屋と中継でつなぐ。
enum Transport { DIRECT, STEAM }

const PLAYER_SCENE: PackedScene = preload("res://scenes/versus/versus_player.tscn")
const DROP_SCENE: PackedScene = preload("res://scenes/dropped_ammo.tscn")
const GUN_SCENE: PackedScene = preload("res://scenes/gun_pickup.tscn")
## 銃を拾った結果のうち、入れ替えたことを表す値 (通信で送る)
const GUN_SWAPPED: int = Loadout.TakeResult.NEEDS_SWAP
## 参加者が、入力と一緒に送る直前の入力の数。どれかが落ちても届くようにする
const INPUT_REDUNDANCY: int = 4
## 部屋のボットの持ち主の番号
const BOT_OWNER: int = 0

## タイトル画面で選んだ遊び方。次に作る試合の画面が読む。
static var next_mode: Mode = Mode.OFFLINE
static var next_address: String = "127.0.0.1"
static var next_transport: Transport = Transport.DIRECT
## Steam で入る部屋 (招待を受けた部屋)
static var next_lobby: int = 0
## 次の試合のマップ (settings.maps の番号) とボットの数。-1 なら settings の値。タイトルが決め、場面の準備で使い切る
static var next_map: int = -1
static var next_bot_count: int = -1

@export var settings: VersusSettings
@export var bot_settings: BotSettings
@export var net_settings: NetSettings

var mode: Mode = next_mode
## 今のマップ (settings.maps の番号)
var map_index: int = 0
## ボットの数 (人とボットの合計は net_settings.max_players まで)
var bot_count: int = 0
## 部屋を立てた人が待合室で選んでいるマップ (始めるときに入れ替える)
var _lobby_map: int = 0
## 部屋に入るときの相手の住所
var address: String = next_address
var transport: Transport = next_transport
## Steam の部屋。部屋を立てた人は作った部屋、入る人は入る部屋
var lobby_id: int = next_lobby
## 待ち受けと接続の番号。0 なら net_settings の番号
var port: int = 0
## 部屋が待ち受ける住所。"*" ならすべて
var bind_address: String = "*"
## 試験用: 部屋を立てた人が自分では遊ばない
var server_only: bool = false
## 試験用: false ならキーボードとマウスを読まない (試験が入力を入れる)
var read_device: bool = true
var session: NetSession

var rules: VersusRules
var phase: Phase = Phase.PLAYING
## 参加者。並びの番号 (枠) が、決まり (rules) の番号と同じ。
var players: Array[Player] = []
## 枠ごとの持ち主。BOT_OWNER ならボット、それ以外は通信の番号 (部屋を立てた人は 1)。
var owners: Array[int] = []
## 枠ごとのキャラクター (settings.characters の番号)
var characters: Array[int] = []
var local_player: Player
var my_slot: int = -1
var random: RandomNumberGenerator = RandomNumberGenerator.new()

## 倒れた人と、生き返るまでの残り時間
var _respawn_left: Dictionary[Player, float] = {}
## 枠ごとの、生き返った回数
var _lives: Array[int] = []
## 枠ごとの体の位置の記録。部屋は弾の巻き戻しに、参加者は他の人をなめらかに映すのに使う
var _histories: Array[PoseHistory] = []
## 枠ごとの、体力の自然回復
var _regens: Array[HealthRegen] = []
## 床に落ちた弾。番号で部屋と参加者の物を対応させる
var _drops: Dictionary[int, ItemPickup] = {}
var _next_drop_id: int = 0
## 床の銃。番号で部屋と参加者の物を対応させる。マップに置いた物は 0 から順に番号を付ける
var _guns: Dictionary[int, GunPickup] = {}
var _next_gun_id: int = 0
## 技で置いた物 (壁、砲台)。番号で部屋と参加者の物を対応させる
var _deployables: Dictionary[int, AbilityDeployable] = {}
var _next_deploy_id: int = 0
var _paused: bool = false
# 部屋だけが使う
## 参加者が待合室で選んだキャラクター (通信の番号 → キャラクターの番号)
var _chosen: Dictionary[int, int] = {}
var _queues: Dictionary[int, InputQueue] = {}
var _view_times: Dictionary[int, float] = {}
var _snapshot_wait: float = 0.0
# 参加者だけが使う
var _seq: int = 0
var _sent: Array[Array] = []
var _prediction: Prediction = Prediction.new()
## 部屋の時計と自分の時計の差
var _clock_offset: float = 0.0
var _clock_ready: bool = false

@onready var _world: Node3D = $World
@onready var _players_node: Node3D = $World/Players
@onready var _pause_menu: PauseMenu = $PauseMenu
## 音楽。試合中は戦闘の曲、待合室と結果は探索の曲
var music: MusicPlayer
@onready var _hud: VersusHud = $Hud


func _ready() -> void:
	UserSettings.ensure_loaded()
	random.randomize()
	music = MusicPlayer.new()
	add_child(music)
	bot_count = next_bot_count if next_bot_count >= 0 else settings.bot_count
	var wanted_map: int = next_map if next_map >= 0 else 0
	next_bot_count = -1
	next_map = -1
	rules = VersusRules.new(settings)
	_pause_menu.resume_requested.connect(_set_paused.bind(false))
	_pause_menu.quit_requested.connect(Title.go_to.bind(get_tree()))
	_hud.again_requested.connect(_play_again)
	_hud.title_requested.connect(Title.go_to.bind(get_tree()))
	_hud.start_requested.connect(_start_match)
	_hud.invite_requested.connect(func() -> void: SteamLink.invite(lobby_id))
	_hud.character_picker.setup(settings.characters)
	_hud.minimap.shot_time = settings.minimap_shot_time
	_hud.minimap.shot_length = settings.minimap_shot_length
	_hud.minimap.hurt_time = settings.minimap_hurt_time
	_hud.character_picker.changed.connect(func(_index: int) -> void: send_character())
	map_index = _built_in_map_index()
	_collect_map_guns()
	_refresh_minimap()
	_hud.setup_match_options(settings.maps, wanted_map, bot_count)
	_hud.map_changed.connect(func(index: int) -> void: _lobby_map = index)
	_hud.bots_changed.connect(func(count: int) -> void: bot_count = count)
	_lobby_map = wanted_map
	match mode:
		Mode.OFFLINE:
			load_map(wanted_map)
			var list: Array[int] = [_my_id()]
			for i: int in bot_count:
				list.append(BOT_OWNER)
			_begin_match(list, _pick_characters(list))
			for player: Player in players:
				player.respawn(_spawn_transform(player), settings.spawn_reserve)
				_protect(player)
		Mode.HOST when transport == Transport.STEAM:
			_open_session()
			_create_steam_lobby()
		Mode.CLIENT when transport == Transport.STEAM:
			_open_session()
			_join_steam_lobby()
		Mode.HOST:
			_open_session()
			if session.host(_port(), bind_address) != OK:
				_close_with("NET_HOST_FAILED")
				return
			phase = Phase.LOBBY
			_show_lobby()
		Mode.CLIENT:
			_open_session()
			phase = Phase.CONNECTING
			if session.join(address, _port()) != OK:
				_close_with("NET_FAILED")
				return
			_hud.show_lobby(tr("NET_CONNECTING").format({"address": address}), false)
	_update_hud()


func _exit_tree() -> void:
	if transport == Transport.STEAM and lobby_id != 0 and SteamLink.started:
		Steam.leaveLobby(lobby_id)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and phase == Phase.PLAYING:
		_set_paused(true)


func _physics_process(delta: float) -> void:
	if phase != Phase.PLAYING or (mode == Mode.OFFLINE and get_tree().paused):
		return
	match mode:
		Mode.OFFLINE:
			_advance_match(delta)
		Mode.HOST:
			_host_tick(delta)
		Mode.CLIENT:
			_client_tick(delta)


func _process(_delta: float) -> void:
	music.fighting = phase == Phase.PLAYING
	if phase == Phase.PLAYING:
		_update_hud()


func _input(event: InputEvent) -> void:
	if phase != Phase.PLAYING:
		return
	if _paused:
		# メニューが使わなかった Esc で再開する。クリックはメニューのボタンへ渡す。
		if not _pause_menu.handle_input(event):
			if event.is_action_pressed("pause"):
				_set_paused(false)
			else:
				return
	elif event.is_action_pressed("pause"):
		_set_paused(true)
	else:
		return
	get_viewport().set_input_as_handled()


## 画面や結果に出す名前。
func display_name(player: Player) -> String:
	if player == local_player:
		return tr("VERSUS_YOU")
	var slot: int = players.find(player)
	if slot < 0 or owners[slot] == BOT_OWNER:
		return tr("VERSUS_BOT").format({"n": slot})
	return tr("VERSUS_PLAYER").format({"n": slot + 1})


func id_of(player: Player) -> int:
	return players.find(player)


func _my_id() -> int:
	if mode == Mode.CLIENT:
		return session.my_id()
	if mode == Mode.HOST and server_only:
		return -1
	return NetSession.SERVER_ID


func _port() -> int:
	return port if port > 0 else net_settings.port


func _open_session() -> void:
	session = NetSession.new(net_settings)
	add_child(session)
	# 届いた知らせを、体が動く前に受け取る。
	move_child(session, 0)
	session.message.connect(_on_message)
	session.peer_joined.connect(_on_peer_joined)
	session.peer_left.connect(_on_peer_left)
	session.joined.connect(_on_joined)
	session.join_failed.connect(_close_with)
	session.disconnected.connect(_close_with.bind("NET_LOST"))


# --- 試合の始まりと終わり ---------------------------------------------------


## 枠の持ち主の一覧と、枠ごとのキャラクターから、参加者を出す。位置は呼んだ側が決める。
func _begin_match(list: Array[int], chosen: Array[int]) -> void:
	_clear_match()
	rules = VersusRules.new(settings)
	for slot: int in list.size():
		_add_player(slot, list[slot], chosen[slot] if slot < chosen.size() else 0)
	phase = Phase.PLAYING
	_hud.hide_lobby()
	_hud.hide_result()
	_set_paused(false)


func _add_player(slot: int, owner: int, character_index: int = 0) -> Player:
	var player: Player = PLAYER_SCENE.instantiate() as Player
	var mine: bool = owner == _my_id()
	player.local = mine
	var character: CharacterSettings = character_of(character_index)
	player.character = character
	player.max_health = character.max_health if character else settings.player_health
	player.name = "Player%d" % slot
	# 通信で遊ぶときは、自分の入力をこの画面が読んで、送ったものと同じ入力で動かす。
	player.device_input = mode == Mode.OFFLINE
	if mode == Mode.CLIENT and not mine:
		player.simulate = false
	if owner == BOT_OWNER and mode != Mode.CLIENT:
		_add_bot(player)
	var abilities: AbilityUser = AbilityUser.new(character.skill if character else null, character.ult if character else null)
	abilities.name = "Abilities"
	# 体力やダメージ、置く物は、部屋 (と通信なし) が決める。
	abilities.authority = mode != Mode.CLIENT
	player.add_child(abilities)
	players.append(player)
	owners.append(owner)
	characters.append(character_index)
	_lives.append(0)
	_histories.append(PoseHistory.new())
	var regen: HealthRegen = HealthRegen.new(settings, character)
	_regens.append(regen)
	rules.add_player()
	_players_node.add_child(player)
	if mine:
		local_player = player
		my_slot = slot
		player.weapon.fired.connect(_hud.minimap.show_shot)
	# ダメージを受けたら回復を待ち直す。自分が撃つか殴ると、生き返った直後の守りは終わる。
	player.damaged.connect(regen.reset)
	player.weapon.fired.connect(func() -> void: player.protected_left = 0.0)
	if mode != Mode.CLIENT:
		player.died.connect(_on_player_died.bind(player))
		player.attacked.connect(_on_attacked.bind(slot))
		abilities.used.connect(_on_ability_used.bind(slot))
		abilities.pushed.connect(_on_pushed)
	if mode == Mode.HOST:
		player.weapon.fired.connect(_on_fired.bind(slot))
		player.weapon.pushed.connect(_on_pushed)
		if owner != BOT_OWNER and not mine:
			_queues[slot] = InputQueue.new()
			player.weapon.resolver = _resolve_shot.bind(slot)
			player.weapon.shot_landed.connect(_on_remote_landed.bind(slot))
			abilities.landed.connect(func(downed: bool) -> void: _on_remote_landed(true, downed, false, slot))
	elif mode == Mode.CLIENT and mine:
		# 他の人への当たりは部屋が決める。手元では壁に当たった跡だけを出す。
		player.weapon.resolver = func(from: Vector3, to: Vector3, _include_self: bool) -> Dictionary:
			return player.weapon.cast(from, to, Player.WORLD_MASK)
	return player


func _add_bot(player: Player) -> void:
	var bot: BotController = BotController.new()
	bot.name = "Bot"
	bot.settings = bot_settings
	bot.random.seed = random.randi()
	player.add_child(bot)


## 今の試合の参加者と落ちた弾を消す。
func _clear_match() -> void:
	for player: Player in players:
		_players_node.remove_child(player)
		player.queue_free()
	for drop: ItemPickup in _drops.values():
		if is_instance_valid(drop):
			drop.queue_free()
	players.clear()
	owners.clear()
	characters.clear()
	_lives.clear()
	_histories.clear()
	_regens.clear()
	_drops.clear()
	_reset_guns()
	for thing: AbilityDeployable in _deployables.values():
		if is_instance_valid(thing):
			thing.queue_free()
	_deployables.clear()
	_next_deploy_id = 0
	_respawn_left.clear()
	_queues.clear()
	_view_times.clear()
	local_player = null
	my_slot = -1
	_seq = 0
	_sent.clear()
	_prediction.clear()


## 部屋を立てた人が「始める」を押した。人を先に、残りをボットで埋める。
func _start_match() -> void:
	if mode != Mode.HOST or phase != Phase.LOBBY:
		return
	session.closed_for_join = true
	_set_lobby_joinable(false)
	var list: Array[int] = []
	if not server_only:
		list.append(NetSession.SERVER_ID)
	for peer: int in session.peers():
		list.append(peer)
	var bots: int = mini(bot_count, net_settings.max_players - list.size())
	for i: int in bots:
		list.append(BOT_OWNER)
	load_map(_lobby_map)
	var chosen: Array[int] = _pick_characters(list)
	_begin_match(list, chosen)
	var spawns: Array = []
	for player: Player in players:
		player.respawn(_spawn_transform(player), settings.spawn_reserve)
		_protect(player)
		spawns.append([player.global_position, player.yaw])
	session.send(0, "start", [list, spawns, chosen, map_index])


func _advance_match(delta: float) -> void:
	_update_guns(delta)
	for slot: int in players.size():
		var player: Player = players[slot]
		var amount: int = _regens[slot].advance(delta, player.health, player.max_health)
		if amount > 0:
			player.heal(amount)
	for player: Player in _respawn_left.keys():
		_respawn_left[player] -= delta
		if _respawn_left[player] <= 0.0:
			_respawn_left.erase(player)
			_respawn(player)
	if rules.advance(delta):
		_end()


func _respawn(player: Player) -> void:
	var slot: int = id_of(player)
	player.respawn(_spawn_transform(player), settings.spawn_reserve)
	_protect(player)
	_lives[slot] += 1
	if mode == Mode.HOST:
		session.send(0, "respawn", [slot, player.global_position, player.yaw, settings.spawn_reserve, _lives[slot]])


## 生き返った直後の守りを付け、体力の回復を待ち直す。
func _protect(player: Player) -> void:
	player.protected_left = settings.spawn_protection_time
	var slot: int = id_of(player)
	if slot >= 0:
		_regens[slot].reset()


## 他の人からいちばん遠い復活地点。
func _spawn_transform(player: Player) -> Transform3D:
	var markers: Array[Node3D] = []
	var spots: Array[Vector3] = []
	for marker: Node in get_tree().get_nodes_in_group("spawn_points"):
		if _world.is_ancestor_of(marker):
			markers.append(marker as Node3D)
			spots.append((marker as Node3D).global_position)
	var others: Array[Vector3] = []
	for other: Player in players:
		if other != player and other.is_inside_tree() and other.health > 0:
			others.append(other.global_position)
	var index: int = VersusRules.choose_spawn(spots, others, random)
	return markers[index].global_transform


func _on_player_died(victim: Player) -> void:
	if phase != Phase.PLAYING:
		return
	var killer: Player = victim.last_attacker as Player
	var killer_slot: int = id_of(killer) if killer else -1
	rules.on_kill(killer_slot, id_of(victim))
	_respawn_left[victim] = settings.respawn_delay
	if mode == Mode.HOST:
		session.send(0, "kill", [killer_slot, id_of(victim)])
	# 倒れた人は、拾える弾を落とす。物理の判定の途中で呼ばれるので、追加は後回しにする。
	var id: int = _next_drop_id
	_next_drop_id += 1
	var drop: ItemPickup = _make_drop(id, victim.global_position)
	drop.taken.connect(_on_drop_taken.bind(id, drop))
	if mode == Mode.HOST:
		session.send(0, "drop", [id, victim.global_position])
	if killer == local_player and victim != local_player:
		_hud.show_notice(tr("VERSUS_YOU_DOWNED").format({"name": display_name(victim)}))
	if rules.finished:
		_end()


func _make_drop(id: int, at: Vector3) -> ItemPickup:
	var drop: ItemPickup = DROP_SCENE.instantiate() as ItemPickup
	drop.position = at
	drop.view_only = mode == Mode.CLIENT
	_drops[id] = drop
	_world.add_child.call_deferred(drop)
	return drop


func _on_drop_taken(id: int, drop: ItemPickup) -> void:
	_drops.erase(id)
	if mode == Mode.HOST:
		session.send(0, "drop_taken", [id, id_of(drop.taker), drop.ammo_given])


# --- 床の銃 -------------------------------------------------------------


## マップを入れ替える (試合の前だけ)。置いていった銃を消し、床の銃を登録し直す。
func load_map(index: int) -> void:
	if settings.maps.is_empty():
		return
	index = clampi(index, 0, settings.maps.size() - 1)
	if index == map_index:
		return
	for id: int in _guns.keys():
		if (_guns[id] as GunPickup).dropped:
			_remove_gun(id)
	_guns.clear()
	_next_gun_id = 0
	var old: Node = _world.get_node_or_null("Map")
	if old:
		# 先に木から外し、古い復活地点と銃が組から抜けるようにする。
		_world.remove_child(old)
		old.queue_free()
	var map: Node = settings.maps[index].scene.instantiate()
	map.name = "Map"
	_world.add_child(map)
	_world.move_child(map, 0)
	map_index = index
	_collect_map_guns()
	_refresh_minimap()


## ミニマップに、今のマップの形を渡す。
func _refresh_minimap() -> void:
	var map: Node = _world.get_node_or_null("Map")
	_hud.minimap.layout = MapLayout.from_scene(map) if map else null


## 場面に最初から置いてあるマップが、マップの一覧の何番目か。一覧になければ -1。
func _built_in_map_index() -> int:
	var map: Node = _world.get_node_or_null("Map")
	if map == null:
		return -1
	for index: int in settings.maps.size():
		if settings.maps[index].scene.resource_path == map.scene_file_path:
			return index
	return -1


func _collect_map_guns() -> void:
	for node: Node in get_tree().get_nodes_in_group("gun_pickups"):
		var gun: GunPickup = node as GunPickup
		if _world.is_ancestor_of(gun):
			gun.id = _next_gun_id
			_guns[gun.id] = gun
			_next_gun_id += 1


## 試合の始めに、置いていった銃を消し、マップの銃をすべて出す。
func _reset_guns() -> void:
	for id: int in _guns.keys():
		var gun: GunPickup = _guns[id]
		if gun.dropped:
			_remove_gun(id)
		else:
			gun.restore()
			gun.time_left = 0.0


## 部屋 (と通信なし) だけが行う。拾う判定と、また現れる、消える時間を進める。
func _update_guns(delta: float) -> void:
	for id: int in _guns.keys():
		var gun: GunPickup = _guns[id]
		if gun.is_available():
			if gun.dropped:
				gun.time_left -= delta
				if gun.time_left <= 0.0:
					_remove_gun(id)
					if mode == Mode.HOST:
						session.send(0, "gun_gone", id)
					continue
			_try_pick(gun)
		else:
			gun.time_left -= delta
			if gun.time_left <= 0.0:
				gun.restore()
				if mode == Mode.HOST:
					session.send(0, "gun_back", id)


## 銃に重なっている人が拾えるか試す。2丁持っている人は、調べるを押すと入れ替える。
func _try_pick(gun: GunPickup) -> void:
	for body: Node3D in gun.get_overlapping_bodies():
		var player: Player = body as Player
		if player == null or player.health <= 0 or not players.has(player) or not gun.reaches(player):
			continue
		var ammo: Array[int] = gun.ammo_for_taker()
		var result: Loadout.TakeResult = player.weapon.take(gun.gun, ammo[1], ammo[0])
		if result == Loadout.TakeResult.ADDED or result == Loadout.TakeResult.AMMO:
			_gun_taken(gun, player, result, ammo)
			return
		if result == Loadout.TakeResult.NEEDS_SWAP and player.input.interact_pressed:
			player.input.interact_pressed = false
			var held: WeaponState = player.weapon.state
			var rounds: int = held.ammo + held.reserve
			var dropped: WeaponSettings = player.weapon.swap(gun.gun, ammo[1], ammo[0])
			if dropped:
				_gun_taken(gun, player, GUN_SWAPPED, ammo)
				_drop_gun(dropped, rounds, player.global_position)
			return


func _gun_taken(gun: GunPickup, player: Player, result: int, ammo: Array[int]) -> void:
	gun.take(player.local)
	if mode == Mode.HOST:
		session.send(0, "gun_taken", [gun.id, id_of(player), result, ammo[0], ammo[1]])
	if gun.dropped:
		_remove_gun(gun.id)
	else:
		gun.time_left = settings.gun_respawn_time


## 部屋 (と通信なし) が、入れ替えで置いていった銃を床に出す。
func _drop_gun(weapon: WeaponSettings, rounds: int, at: Vector3) -> void:
	var id: int = _next_gun_id
	_next_gun_id += 1
	_add_dropped_gun(id, weapon, rounds, at)
	if mode == Mode.HOST:
		session.send(0, "gun_drop", [id, settings.weapons.find(weapon), rounds, at])


func _add_dropped_gun(id: int, weapon: WeaponSettings, rounds: int, at: Vector3) -> void:
	var gun: GunPickup = GUN_SCENE.instantiate() as GunPickup
	gun.gun = weapon
	gun.id = id
	gun.dropped = true
	gun.rounds = rounds
	gun.time_left = settings.dropped_gun_time
	gun.position = at
	_guns[id] = gun
	_world.add_child(gun)


## 床の銃を消す。拾った音が鳴り終わるまで待ってから消す。
func _remove_gun(id: int) -> void:
	var gun: GunPickup = _guns.get(id)
	_guns.erase(id)
	if not is_instance_valid(gun):
		return
	gun.take(false)
	get_tree().create_timer(1.0).timeout.connect(gun.queue_free)


## 参加者: 部屋から、誰かが銃を拾ったと届いた。
func _client_gun_taken(data: Array) -> void:
	var gun: GunPickup = _guns.get(int(data[0]))
	var slot: int = int(data[1])
	var mine: bool = slot == my_slot
	if is_instance_valid(gun):
		gun.take(mine)
		if gun.dropped:
			_remove_gun(gun.id)
		if mine and local_player:
			var ammo: int = int(data[3])
			var reserve: int = int(data[4])
			if int(data[2]) == GUN_SWAPPED:
				local_player.weapon.swap(gun.gun, reserve, ammo)
			else:
				local_player.weapon.take(gun.gun, reserve, ammo)


## 撃った物を通信で伝える番号。銃なら settings.weapons の番号、素手なら負の数。
func _fire_code(weapon: Weapon) -> int:
	if weapon.holstered:
		return -1 - weapon.last_melee
	return maxi(settings.weapons.find(weapon.settings), 0)


## 手に持っている物を通信で伝える番号。銃なら settings.weapons の番号、銃をしまっていれば -1。
func _held_code(weapon: Weapon) -> int:
	if weapon.holstered:
		return -1
	return maxi(settings.weapons.find(weapon.settings), 0)


## 参加者: 他の人が手に持っている物を、体の絵に持たせる。
func _show_held(slot: int, code: int) -> void:
	var model: VersusModel = players[slot].get_node_or_null("Model") as VersusModel
	if model == null:
		return
	if code < 0:
		model.show_held(null)
	elif code < settings.weapons.size():
		model.show_held(settings.weapons[code])


func _show_remote_fire(slot: int, code: int) -> void:
	var weapon: Weapon = players[slot].weapon
	if code < 0:
		weapon.show_remote_fire(null, (-1 - code) as Weapon.Melee)
	elif code < settings.weapons.size():
		weapon.show_remote_fire(settings.weapons[code])


## 部屋 (と通信なし): slot の人が技を使った。置く物があれば出し、参加者にも出させる。
func _on_ability_used(ability_slot: AbilityState.Slot, ability: AbilitySettings, slot: int) -> void:
	if ability.deploy == AbilitySettings.Deploy.NONE:
		return
	var id: int = _next_deploy_id
	_next_deploy_id += 1
	var at: Transform3D = AbilityDeployable.place_in_front(players[slot], ability.deploy_distance)
	_spawn_deployable(id, slot, ability_slot, at)
	if mode == Mode.HOST:
		session.send(0, "deploy", [id, slot, ability_slot, at.origin, players[slot].yaw])


## 技で置く物を出す。参加者の画面では、決める側ではない (見た目と当たりだけ)。
func _spawn_deployable(id: int, slot: int, ability_slot: int, at: Transform3D) -> void:
	if slot < 0 or slot >= players.size() or players[slot].abilities == null:
		return
	var ability: AbilitySettings = players[slot].abilities.settings_of(ability_slot as AbilityState.Slot)
	if ability == null:
		return
	var thing: AbilityDeployable
	match ability.deploy:
		AbilitySettings.Deploy.WALL:
			thing = AbilityWall.new()
		AbilitySettings.Deploy.TURRET:
			var turret: AbilityTurret = AbilityTurret.new()
			if mode == Mode.HOST:
				turret.fired_at.connect(func(to: Vector3) -> void: session.send(0, "turret", [id, to], false))
			thing = turret
		_:
			return
	thing.name = "Deployable%d" % id
	thing.setup(at, players[slot], ability, id, mode != Mode.CLIENT)
	if mode == Mode.HOST:
		thing.broken.connect(func() -> void: session.send(0, "deploy_gone", id))
	thing.tree_exited.connect(func() -> void:
		if _deployables.get(id) == thing:
			_deployables.erase(id)
	)
	_deployables[id] = thing
	_world.add_child(thing)


## 部屋: 蹴られた人が通信の参加者なら、押されたことを伝える。
func _on_pushed(target: Player, push: Vector3) -> void:
	var slot: int = id_of(target)
	if slot >= 0 and owners[slot] != BOT_OWNER and owners[slot] != _my_id():
		session.send(owners[slot], "push", push)


func _update_hud() -> void:
	_hud.minimap.player = local_player
	_hud.ability_panel.show_state(local_player.abilities if local_player else null)
	if local_player == null:
		_hud.show_status(rules.time_left, 0, 1)
		_hud.show_hint("")
		return
	_hud.show_status(rules.time_left, rules.score(my_slot), rules.rank_of(my_slot))
	var killer: Player = local_player.last_attacker as Player
	var by: String = display_name(killer) if killer and killer != local_player else ""
	_hud.show_down(by, _respawn_left.get(local_player, 0.0))
	_hud.show_hint(_swap_hint())
	_hud.show_protection(local_player.protected_left)


## 2丁持っていて、持っていない銃の上にいるときの案内。
func _swap_hint() -> String:
	if local_player.health <= 0 or not local_player.weapon.loadout.is_full():
		return ""
	for gun: GunPickup in _guns.values():
		if is_instance_valid(gun) and gun.is_available() and gun.overlaps_body(local_player) and gun.reaches(local_player) and local_player.weapon.loadout.has(gun.gun) < 0:
			var key: String = UserSettings.describe(UserSettings.event_of(&"interact"))
			return tr("WEAPON_SWAP_HINT").format({"key": key, "name": tr(gun.gun.name_key)})
	return ""


func _end() -> void:
	if phase != Phase.PLAYING:
		return
	phase = Phase.ENDED
	_update_hud()
	get_tree().paused = true
	_paused = false
	_pause_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var rows: Array[Array] = []
	for id: int in rules.ranking():
		rows.append([rules.rank_of(id), display_name(players[id]), rules.score(id), players[id] == local_player])
	_hud.show_result(rows, mode != Mode.CLIENT)
	if mode == Mode.HOST:
		session.send(0, "end", null)


func _play_again() -> void:
	get_tree().paused = false
	if mode == Mode.OFFLINE:
		# 作り直した場面でも、同じマップとボットの数で遊ぶ。
		next_map = map_index
		next_bot_count = bot_count
		get_tree().reload_current_scene.call_deferred()
		return
	# 通信では、つながりを保ったまま待合室へ戻る。
	_back_to_lobby()
	session.send(0, "lobby", null)


func _back_to_lobby() -> void:
	get_tree().paused = false
	_clear_match()
	rules = VersusRules.new(settings)
	phase = Phase.LOBBY
	_hud.hide_result()
	_paused = false
	_pause_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if mode == Mode.HOST:
		session.closed_for_join = false
		_set_lobby_joinable(true)
	_show_lobby()


# --- Steam の部屋 -------------------------------------------------------


## 招待された人だけが入れる部屋を作る。できたら、その部屋で待ち受ける。
func _create_steam_lobby() -> void:
	if not SteamLink.start():
		_close_with("NET_STEAM_MISSING")
		return
	phase = Phase.CONNECTING
	_hud.show_lobby(tr("NET_STEAM_CREATING"), false)
	Steam.lobby_created.connect(_on_lobby_created, CONNECT_ONE_SHOT)
	Steam.createLobby(Steam.LOBBY_TYPE_PRIVATE, net_settings.max_players)


func _on_lobby_created(result: int, created: int) -> void:
	if not is_inside_tree():
		return
	if result != Steam.RESULT_OK:
		_close_with("NET_STEAM_FAILED")
		return
	lobby_id = created
	# テスト用アプリは他の開発者と共有なので、目印と版を書いておき、入る側で確かめる。
	Steam.setLobbyData(lobby_id, "game", SteamLink.GAME_KEY)
	Steam.setLobbyData(lobby_id, "version", NetSession.VERSION)
	if session.host_steam(lobby_id) != OK:
		_close_with("NET_STEAM_FAILED")
		return
	phase = Phase.LOBBY
	_show_lobby()


## 招待された部屋に入る。入れたら、目印と版を確かめてから部屋の持ち主へつなぐ。
func _join_steam_lobby() -> void:
	if not SteamLink.start():
		_close_with("NET_STEAM_MISSING")
		return
	phase = Phase.CONNECTING
	_hud.show_lobby(tr("NET_STEAM_JOINING"), false)
	Steam.lobby_joined.connect(_on_lobby_joined)
	Steam.joinLobby(lobby_id)


func _on_lobby_joined(joined_lobby: int, _permissions: int, _locked: bool, response: int) -> void:
	if joined_lobby != lobby_id or not is_inside_tree():
		return
	Steam.lobby_joined.disconnect(_on_lobby_joined)
	if response != Steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		_close_with("NET_FAILED")
		return
	if Steam.getLobbyData(lobby_id, "game") != SteamLink.GAME_KEY:
		_close_with("NET_FAILED")
		return
	if Steam.getLobbyData(lobby_id, "version") != NetSession.VERSION:
		_close_with("NET_VERSION")
		return
	if session.join_steam(lobby_id) != OK:
		_close_with("NET_FAILED")


## 試合中は、招待を受けても部屋に入れないようにする。
func _set_lobby_joinable(joinable: bool) -> void:
	if transport == Transport.STEAM and lobby_id != 0:
		Steam.setLobbyJoinable(lobby_id, joinable)


## 遊べなくなったことを知らせる。reason は翻訳キー。
func _close_with(reason: String) -> void:
	phase = Phase.CLOSED
	get_tree().paused = false
	_paused = false
	_pause_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hud.hide_result()
	_hud.show_lobby(tr(reason), false)


func _show_lobby() -> void:
	var count: int = session.peers().size() + (0 if server_only else 1)
	if mode == Mode.HOST and transport == Transport.STEAM:
		_hud.show_lobby(tr("NET_LOBBY_STEAM").format({"count": count}), true, true, true)
	elif mode == Mode.HOST:
		var addresses: PackedStringArray = []
		for ip: String in IP.get_local_addresses():
			if ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254."):
				addresses.append(ip)
		var text: String = tr("NET_LOBBY_HOST").format({
			"address": ", ".join(addresses) if not addresses.is_empty() else "127.0.0.1",
			"port": _port(),
			"count": count,
		})
		_hud.show_lobby(text, true, false, true)
	else:
		_hud.show_lobby(tr("NET_LOBBY_WAIT").format({"count": "-"}), false, false, true)


func _set_paused(paused: bool) -> void:
	_paused = paused
	# 通信で遊ぶときは、メニューを開いても試合は止めない。
	if mode == Mode.OFFLINE:
		get_tree().paused = paused
	if paused:
		_pause_menu.open()
	else:
		_pause_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED


## 通信で遊ぶとき、自分の入力を読む。メニューを開いている間は、何も押していないことにする。
func _read_local_input() -> void:
	if local_player == null or not read_device:
		return
	if _paused:
		local_player.input.clear()
	else:
		local_player.input.read_local()


# --- 部屋 ---------------------------------------------------------------


func _host_tick(delta: float) -> void:
	_read_local_input()
	var now: float = session.time
	# 前の更新で動いた後の位置を記録し、決まった間隔で全員へ送る。
	for slot: int in players.size():
		_histories[slot].add(_pose_of(slot, now))
	_snapshot_wait -= delta
	if _snapshot_wait <= 0.0:
		_snapshot_wait += 1.0 / net_settings.snapshot_rate
		_send_snapshot(now)
	# 参加者から届いた入力を1つずつ使う。
	for slot: int in _queues:
		var packet: Array = _queues[slot].next()
		var player: Player = players[slot]
		# 届いていない間は止めておき、届いた入力で参加者と同じだけ動かす。
		player.simulate = not packet.is_empty()
		if packet.is_empty():
			continue
		NetInput.apply(packet, player.input)
		if player.health > 0:
			player.set_aim(NetInput.yaw_of(packet), NetInput.pitch_of(packet))
		_view_times[slot] = NetInput.view_time_of(packet)
	_advance_match(delta)


func _pose_of(slot: int, time: float) -> PoseHistory.Pose:
	var player: Player = players[slot]
	return PoseHistory.Pose.new(
		time, player.global_position, player.yaw, player.pitch, player.body_height(), player.health > 0, _lives[slot]
	)


func _send_snapshot(now: float) -> void:
	var bodies: Array = []
	for slot: int in players.size():
		var player: Player = players[slot]
		var ack: int = _queues[slot].last_seq if _queues.has(slot) else -1
		var ability: Array = player.abilities.pack() if player.abilities else []
		bodies.append([player.global_position, player.yaw, player.pitch, player.body_height(), player.health, _lives[slot], ack, _held_code(player.weapon), ability])
	session.send(0, "snap", [now, rules.time_left, bodies], false)


## 参加者の弾の当たりを決める。壁は今の世界で、体は撃った人の画面に映っていた時刻の位置で調べる。
func _resolve_shot(from: Vector3, to: Vector3, include_self: bool, slot: int) -> Dictionary:
	var shooter: Player = players[slot]
	var hit: Dictionary = shooter.weapon.cast(from, to, Player.WORLD_MASK)
	var direction: Vector3 = from.direction_to(to)
	var limit: float = from.distance_to(hit["position"] if not hit.is_empty() else to)
	var now: float = session.time
	var time: float = clampf(_view_times.get(slot, now), now - net_settings.max_rewind, now)
	var target: int = -1
	var weak: bool = false
	for other: int in players.size():
		if (other == slot and not include_self) or players[other].health <= 0:
			continue
		# 跳ね返って自分に当たる弾は、巻き戻さず今の自分の体で調べる。
		var pose: PoseHistory.Pose = _histories[other].latest() if other == slot else _histories[other].sample(time)
		if pose == null or pose.life != _lives[other]:
			continue
		var result: Array = LagCompensation.hit_body(from, direction, limit, pose)
		if not result.is_empty() and result[0] < limit:
			limit = result[0]
			target = other
			weak = result[1]
	if target < 0:
		return hit
	return {"collider": players[target].hitbox(weak), "position": from + direction * limit, "normal": -direction}


func _on_remote_landed(damaged: bool, downed: bool, weak: bool, slot: int) -> void:
	if damaged and owners[slot] != BOT_OWNER:
		session.send(owners[slot], "hit", [downed, weak])


## 部屋: slot の人が source に撃たれた。撃たれた人の画面のミニマップに、撃った相手への向きを出す。
func _on_attacked(source: Node3D, slot: int) -> void:
	var from: Vector2 = Vector2(source.global_position.x, source.global_position.z)
	if players[slot] == local_player:
		_hud.minimap.show_hurt(from)
	elif mode == Mode.HOST and owners[slot] != BOT_OWNER:
		session.send(owners[slot], "hurt_from", [from.x, from.y])


func _on_fired(slot: int) -> void:
	for peer: int in session.peers():
		if peer != owners[slot]:
			session.send(peer, "fired", [slot, _fire_code(players[slot].weapon)], false)


func _on_peer_joined(_id: int) -> void:
	if phase == Phase.LOBBY:
		_show_lobby()
		session.send(0, "lobby_count", session.peers().size() + (0 if server_only else 1))


## 参加者が抜けた。試合中なら、その枠はボットが引き継ぐ。
func _on_peer_left(id: int) -> void:
	_chosen.erase(id)
	var slot: int = owners.find(id)
	if slot >= 0:
		owners[slot] = BOT_OWNER
		_queues.erase(slot)
		var player: Player = players[slot]
		player.weapon.resolver = Callable()
		player.input.clear()
		player.simulate = true
		_add_bot(player)
		session.send(0, "left", slot)
	if phase == Phase.LOBBY:
		_on_peer_joined(id)


# --- 参加者 -------------------------------------------------------------


func _on_joined() -> void:
	phase = Phase.LOBBY
	_show_lobby()
	send_character()


func _client_tick(delta: float) -> void:
	_read_local_input()
	if local_player:
		# 前の更新で、その番号の入力で動いた後の位置を覚えておく。
		_prediction.record(_seq, local_player.global_position)
		_seq += 1
		var packet: Array = NetInput.encode(
			_seq, local_player.input, local_player.yaw, local_player.aim_pitch(), _render_time()
		)
		_sent.append(packet)
		while _sent.size() > INPUT_REDUNDANCY:
			_sent.pop_front()
		session.send(0, "input", _sent.duplicate(), false)
	var render: float = _render_time()
	for slot: int in players.size():
		if slot == my_slot:
			continue
		var pose: PoseHistory.Pose = _histories[slot].sample(render)
		if pose:
			players[slot].set_remote_pose(pose.position, pose.yaw, pose.pitch, pose.height)
	# 倒れている時間と残り時間は、部屋から次の知らせが届くまで手元で進める。
	for player: Player in _respawn_left.keys():
		_respawn_left[player] = maxf(_respawn_left[player] - delta, 0.0)
	rules.time_left = maxf(rules.time_left - delta, 0.0)


## 他の人の体を映す時刻 (部屋の時計)。届いた位置より少し前を映し、間を補う。
func _render_time() -> float:
	return session.time + _clock_offset - net_settings.interpolation_delay


func _update_clock(server_time: float) -> void:
	var offset: float = server_time - session.time
	# 早く届いたものほど遅れが少ないので、差が大きくなる方へはすぐ合わせる。
	if not _clock_ready or offset > _clock_offset:
		_clock_offset = offset
		_clock_ready = true
	else:
		_clock_offset = lerpf(_clock_offset, offset, 0.05)


func _on_message(from: int, kind: String, data: Variant) -> void:
	if mode == Mode.HOST:
		if kind == "character":
			if typeof(data) == TYPE_INT or typeof(data) == TYPE_FLOAT:
				_chosen[from] = clampi(int(data), 0, maxi(settings.characters.size() - 1, 0))
			return
		if kind == "input" and phase == Phase.PLAYING and typeof(data) == TYPE_ARRAY:
			var slot: int = owners.find(from)
			if _queues.has(slot):
				for packet: Variant in data:
					if NetInput.is_valid(packet):
						_queues[slot].push(packet)
		return
	if from != NetSession.SERVER_ID:
		return
	match kind:
		"lobby_count":
			if phase == Phase.LOBBY:
				_hud.show_lobby(tr("NET_LOBBY_WAIT").format({"count": int(data)}), false, false, true)
		"start":
			if phase == Phase.LOBBY:
				_client_start(data)
		"lobby":
			if phase == Phase.PLAYING or phase == Phase.ENDED:
				_back_to_lobby()
	if phase != Phase.PLAYING:
		return
	match kind:
		"snap":
			_client_snapshot(data)
		"respawn":
			_client_respawn(data)
		"kill":
			_client_kill(data)
		"fired":
			var slot: int = int(data[0])
			if slot != my_slot and slot >= 0 and slot < players.size():
				_show_remote_fire(slot, int(data[1]))
				players[slot].protected_left = 0.0
		"push":
			if local_player:
				local_player.push(data)
		"gun_taken":
			_client_gun_taken(data)
		"gun_drop":
			var index: int = int(data[1])
			if index >= 0 and index < settings.weapons.size():
				_add_dropped_gun(int(data[0]), settings.weapons[index], int(data[2]), data[3])
		"gun_back":
			var back: GunPickup = _guns.get(int(data))
			if is_instance_valid(back):
				back.restore()
		"gun_gone":
			_remove_gun(int(data))
		"hit":
			if local_player:
				local_player.weapon.confirm_hit(bool(data[0]), bool(data[1]))
		"deploy":
			var spot: Transform3D = Transform3D(Basis(Vector3.UP, float(data[4])), data[3])
			_spawn_deployable(int(data[0]), int(data[1]), int(data[2]), spot)
		"deploy_gone":
			var gone: AbilityDeployable = _deployables.get(int(data))
			if is_instance_valid(gone):
				gone.break_apart()
		"turret":
			var turret: AbilityTurret = _deployables.get(int(data[0])) as AbilityTurret
			if is_instance_valid(turret):
				turret.show_fire(data[1])
		"hurt_from":
			_hud.minimap.show_hurt(Vector2(float(data[0]), float(data[1])))
		"drop":
			_make_drop(int(data[0]), data[1])
		"drop_taken":
			var drop: ItemPickup = _drops.get(int(data[0]))
			_drops.erase(int(data[0]))
			var mine: bool = int(data[1]) == my_slot
			if is_instance_valid(drop):
				drop.take(mine)
			if mine:
				local_player.weapon.state.add_reserve(int(data[2]))
		"left":
			owners[int(data)] = BOT_OWNER
		"end":
			_end()


func _client_start(data: Array) -> void:
	if data.size() > 3:
		load_map(int(data[3]))
	var list: Array[int] = []
	list.assign(data[0])
	var chosen: Array[int] = []
	for index: Variant in data[2]:
		chosen.append(clampi(int(index), 0, maxi(settings.characters.size() - 1, 0)))
	_begin_match(list, chosen)
	_clock_ready = false
	for slot: int in players.size():
		var spawn: Array = data[1][slot]
		players[slot].respawn(Transform3D(Basis(Vector3.UP, spawn[1]), spawn[0]), settings.spawn_reserve)
		_protect(players[slot])


func _client_snapshot(data: Array) -> void:
	var server_time: float = data[0]
	_update_clock(server_time)
	rules.time_left = data[1]
	var bodies: Array = data[2]
	for slot: int in mini(bodies.size(), players.size()):
		var body: Array = bodies[slot]
		var player: Player = players[slot]
		var life: int = body[5]
		# 生き返る前の古い知らせは使わない。
		if life < _lives[slot]:
			continue
		if slot != my_slot:
			_histories[slot].add(PoseHistory.Pose.new(server_time, body[0], body[1], body[2], body[3], int(body[4]) > 0, life))
			if body.size() > 7:
				_show_held(slot, int(body[7]))
		if body.size() > 8 and typeof(body[8]) == TYPE_ARRAY:
			var abilities: AbilityUser = player.get_node_or_null("Abilities") as AbilityUser
			if abilities:
				abilities.apply_packed(body[8])
		if life != _lives[slot]:
			continue
		player.apply_server_health(body[4])
		if slot == my_slot and player.health > 0:
			var fix: Vector3 = _prediction.correction(body[6], body[0], net_settings.correction_threshold)
			if not fix.is_zero_approx():
				player.global_position += fix


func _client_respawn(data: Array) -> void:
	var slot: int = data[0]
	var player: Player = players[slot]
	player.respawn(Transform3D(Basis(Vector3.UP, data[2]), data[1]), data[3])
	_protect(player)
	_lives[slot] = data[4]
	_respawn_left.erase(player)
	_histories[slot].clear()
	if slot == my_slot:
		_prediction.clear()


func _client_kill(data: Array) -> void:
	var killer: int = data[0]
	var victim: Player = players[int(data[1])]
	rules.on_kill(killer, int(data[1]))
	victim.last_attacker = players[killer] if killer >= 0 else null
	_respawn_left[victim] = settings.respawn_delay
	if killer == my_slot and victim != local_player:
		_hud.show_notice(tr("VERSUS_YOU_DOWNED").format({"name": display_name(victim)}))


# --- キャラクター -----------------------------------------------------------


## 番号のキャラクター。一覧が空なら null (標準の体)。
func character_of(index: int) -> CharacterSettings:
	if settings.characters.is_empty():
		return null
	return settings.characters[clampi(index, 0, settings.characters.size() - 1)]


## 自分が選んだキャラクターの番号 (設定に保存した物)。
func my_character() -> int:
	return clampi(UserSettings.versus_character, 0, maxi(settings.characters.size() - 1, 0))


## 枠の持ち主の一覧から、枠ごとのキャラクターを決める。人は選んだ物、ボットはランダム。
func _pick_characters(list: Array[int]) -> Array[int]:
	var chosen: Array[int] = []
	for owner: int in list:
		if owner == BOT_OWNER:
			chosen.append(random.randi_range(0, maxi(settings.characters.size() - 1, 0)))
		elif owner == _my_id():
			chosen.append(my_character())
		else:
			chosen.append(_chosen.get(owner, 0))
	return chosen


## 参加者: 選んだキャラクターを部屋へ知らせる (待合室に入ったときと、選び直したとき)。
func send_character() -> void:
	if mode == Mode.CLIENT and session and phase == Phase.LOBBY:
		session.send(NetSession.SERVER_ID, "character", my_character())
