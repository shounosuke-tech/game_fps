class_name SteamLink
extends RefCounted
## Steam とのつながり。タイトル画面が最初に開いたときにつなぐ。
## Steam が動いていなければ、Steam を使う遊び方だけが使えなくなる。他はそのまま遊べる。
## 招待を受けたら、どの画面にいても、その部屋に入る試合の画面へ移る。

## 部屋の目印。テスト用アプリ (480) は世界中の開発者が共有しているので、他のゲームの部屋と区別する
const GAME_KEY: String = "game_fps"
## Steam の初期化が成功したときの値 (STEAM_API_INIT_RESULT_OK)
const INIT_OK: int = 0
const SETTINGS_PATH: String = "res://config/net_settings.tres"

static var started: bool = false
## 初期化に失敗した理由 (Steam の返した文)
static var failure: String = ""
static var _tried: bool = false


## Steam につなぐ。2回目からは最初の結果を返す。自動テスト (画面なし) ではつながない。
static func start() -> bool:
	if _tried:
		return started
	_tried = true
	if DisplayServer.get_name() == "headless":
		failure = "headless"
		return false
	if not Engine.has_singleton("Steam"):
		failure = "GodotSteam is not loaded"
		return false
	var settings: NetSettings = load(SETTINGS_PATH) as NetSettings
	# embed_callbacks: Steam からの知らせを、毎フレーム自動で受け取る。
	var result: Dictionary = Steam.steamInitEx(settings.steam_app_id, true)
	started = int(result.get("status", -1)) == INIT_OK
	if not started:
		failure = str(result.get("verbal", result))
		push_warning("Steam に接続できない: %s" % failure)
		return false
	Steam.join_requested.connect(_on_join_requested)
	# 終わるときに知らせの受け取りをやめる。つないだままだと、終わるときに落ちる。
	(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(_stop)
	# Steam から「部屋に入る」で起動されたとき。
	var args: PackedStringArray = OS.get_cmdline_args()
	var at: int = args.find("+connect_lobby")
	if at >= 0 and at + 1 < args.size():
		_accept.call_deferred(int(args[at + 1]))
	return true


static func _stop() -> void:
	if Steam.join_requested.is_connected(_on_join_requested):
		Steam.join_requested.disconnect(_on_join_requested)
	Steam.steamShutdown()
	started = false


static func _on_join_requested(lobby_id: int, _friend: int) -> void:
	_accept(lobby_id)


## 友達を招待する画面 (Steam のオーバーレイ) を開く。
static func invite(lobby_id: int) -> void:
	if started:
		Steam.activateGameOverlayInviteDialog(lobby_id)


static func _accept(lobby_id: int) -> void:
	VersusMain.next_mode = VersusMain.Mode.CLIENT
	VersusMain.next_transport = VersusMain.Transport.STEAM
	VersusMain.next_lobby = lobby_id
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.paused = false
	tree.change_scene_to_file.call_deferred(Title.VERSUS_SCENE_PATH)
