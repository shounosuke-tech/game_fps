class_name NetSession
extends Node
## 通信のつながり (部屋を立てる、部屋に入る、送る、受け取る)。
## 試合の中身は知らない。送る物は「種類」と「中身」の組で、受け取ると message を出す。
## この節より下に、専用の通信の仕組み (MultiplayerAPI) を置く。同じプログラムに部屋と参加者を並べて試験できる。

## 参加者が、同じゲームの同じ版かを確かめる文字列。中身が変わったら上げる
const VERSION: String = "c1-1"
const SERVER_ID: int = 1

signal peer_joined(id: int)
signal peer_left(id: int)
## 参加者として、部屋に入れた (版の確認も済んだ)
signal joined
## 部屋に入れなかった。reason は翻訳キー
signal join_failed(reason: String)
## 部屋とのつながりが切れた
signal disconnected
signal message(from: int, kind: String, data: Variant)

var settings: NetSettings
## 自分の版。試験で違う版を名乗るときだけ変える
var version: String = VERSION
## 通信が始まってからの時間 (秒)。物理の更新ごとに進む
var time: float = 0.0
var is_server: bool = false
var is_active: bool = false
## 部屋だけが使う。版の確認が済んだ参加者
var verified: Dictionary[int, bool] = {}
## 部屋に入る人の受け付けをやめるなら true (試合中など)
var closed_for_join: bool = false

var _api: SceneMultiplayer
var _peer: MultiplayerPeer
## 遅らせて受け取るための、[受け取る時刻, 送った人, 種類, 中身]
var _inbox: Array[Array] = []


func _init(net_settings: NetSettings) -> void:
	settings = net_settings
	name = "NetSession"


func _enter_tree() -> void:
	_api = SceneMultiplayer.new()
	get_tree().set_multiplayer(_api, get_path())
	_api.peer_connected.connect(_on_peer_connected)
	_api.peer_disconnected.connect(_on_peer_disconnected)
	_api.connected_to_server.connect(_on_connected)
	_api.connection_failed.connect(join_failed.emit.bind("NET_FAILED"))
	_api.server_disconnected.connect(_on_server_disconnected)


func _exit_tree() -> void:
	close()


## 部屋を立てる。bind_address を指定すると、その住所だけで待ち受ける (試験で使う)。
func host(port: int, bind_address: String = "*") -> Error:
	var enet: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	enet.set_bind_ip(bind_address)
	var error: Error = enet.create_server(port, settings.max_players - 1)
	if error != OK:
		return error
	return _use(enet, true)


func join(address: String, port: int) -> Error:
	var enet: ENetMultiplayerPeer = ENetMultiplayerPeer.new()
	var error: Error = enet.create_client(address, port)
	if error != OK:
		return error
	return _use(enet, false)


## Steam の部屋 (自分が作って入っている部屋) で、部屋を立てる。通信は Steam の中継を通る。
func host_steam(lobby_id: int) -> Error:
	var steam: SteamMultiplayerPeer = SteamMultiplayerPeer.new()
	var error: Error = steam.host_with_lobby(lobby_id)
	if error != OK:
		return error
	return _use(steam, true)


## 入っている Steam の部屋の持ち主へつなぐ。
func join_steam(lobby_id: int) -> Error:
	var steam: SteamMultiplayerPeer = SteamMultiplayerPeer.new()
	var error: Error = steam.connect_to_lobby(lobby_id)
	if error != OK:
		return error
	return _use(steam, false)


func _use(peer: MultiplayerPeer, server: bool) -> Error:
	_peer = peer
	_api.multiplayer_peer = peer
	is_server = server
	is_active = true
	return OK


func close() -> void:
	if _peer:
		_peer.close()
	if _api:
		_api.multiplayer_peer = null
	_peer = null
	is_active = false
	verified.clear()
	_inbox.clear()


func my_id() -> int:
	return _api.get_unique_id() if is_active else 0


## to に送る。to が 0 なら全員 (部屋が送るとき)。reliable なら必ず届き、順番も保つ。
func send(to: int, kind: String, data: Variant, reliable: bool = true) -> void:
	if not is_active:
		return
	if is_server and to == 0:
		for id: int in verified:
			_send_one(id, kind, data, reliable)
		return
	_send_one(SERVER_ID if to == 0 else to, kind, data, reliable)


## 部屋の参加者 (版の確認が済んだ人)。
func peers() -> Array[int]:
	var list: Array[int] = []
	list.assign(verified.keys())
	return list


## 部屋から参加者を外す。
func kick(id: int, reason: String) -> void:
	_send_one(id, "_reject", reason, true)
	# 知らせが届いてから切る。
	get_tree().create_timer(0.2, true, true).timeout.connect(func() -> void:
		if _peer and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and _api.get_peers().has(id):
			_peer.disconnect_peer(id)
	)


func _physics_process(delta: float) -> void:
	time += delta
	while not _inbox.is_empty() and _inbox[0][0] <= time:
		var item: Array = _inbox.pop_front()
		_deliver(item[1], item[2], item[3])


func _send_one(to: int, kind: String, data: Variant, reliable: bool) -> void:
	if reliable:
		_receive_reliable.rpc_id(to, kind, data)
	else:
		_receive_fast.rpc_id(to, kind, data)


@rpc("any_peer", "call_remote", "reliable")
func _receive_reliable(kind: String, data: Variant) -> void:
	_receive(_api.get_remote_sender_id(), kind, data)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _receive_fast(kind: String, data: Variant) -> void:
	_receive(_api.get_remote_sender_id(), kind, data)


func _receive(from: int, kind: String, data: Variant) -> void:
	if settings.simulated_latency > 0.0:
		_inbox.append([time + settings.simulated_latency, from, kind, data])
	else:
		_deliver(from, kind, data)


func _deliver(from: int, kind: String, data: Variant) -> void:
	if not is_active:
		return
	match kind:
		"_hello":
			if not is_server:
				return
			if str(data) != version:
				kick(from, "NET_VERSION")
			elif closed_for_join:
				kick(from, "NET_IN_MATCH")
			else:
				verified[from] = true
				_send_one(from, "_welcome", null, true)
				peer_joined.emit(from)
			return
		"_welcome":
			joined.emit()
			return
		"_reject":
			join_failed.emit(str(data))
			close()
			return
	# 版の確認が済んでいない相手からは受け取らない。
	if is_server and not verified.has(from):
		return
	message.emit(from, kind, data)


func _on_peer_connected(_id: int) -> void:
	pass


func _on_peer_disconnected(id: int) -> void:
	if verified.erase(id):
		peer_left.emit(id)


func _on_connected() -> void:
	_send_one(SERVER_ID, "_hello", version, true)


func _on_server_disconnected() -> void:
	close()
	disconnected.emit()
