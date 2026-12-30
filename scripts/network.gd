extends Node

## Лобби по IP и заезд на карте classic.
## Хост открывает UDP-порт, друг подключается по локальному IP.

signal roster_changed
signal status_changed(text: String)

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 7
const RACE_SCENE := "res://tracks/gamemap.tscn"
const MENU_SCENE := "res://ui/multiplayer/multiplayer_menu.tscn"

const CAR_SCENES := {
	"lada": "res://cars/lada/car/lada.tscn",
	"zaz": "res://cars/zaz/car/zaz.tscn",
	"bmw": "res://cars/bmw/car/bmw.tscn",
	"v1": "res://cars/v1/car/v1.tscn",
}

var players: Dictionary = {}
var nickname := "бомба"
var local_car := "lada"
var listen_port := DEFAULT_PORT
var is_race := false
var status_text := ""

var _suppress := false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func scene_key(car: String) -> String:
	var key := car if CAR_SCENES.has(car) else "lada"
	if not ResourceLoader.exists(CAR_SCENES[key]):
		return "lada"
	return key


func scene_for_car(car: String) -> String:
	return CAR_SCENES[scene_key(car)]


func clean_name(raw: String) -> String:
	var trimmed := raw.strip_edges()
	if trimmed.is_empty():
		return "бомба"
	return trimmed.substr(0, 16)


func lan_addresses() -> PackedStringArray:
	var found := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.contains(":"):
			continue
		if address.begins_with("127.") or address.begins_with("169.254."):
			continue
		found.append(address)
	return found


func host(port: int) -> bool:
	close_session()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		_set_status("не получилось открыть порт %d" % port)
		return false
	listen_port = port
	multiplayer.multiplayer_peer = peer
	is_race = false
	players = {
		"1": {"car": scene_key(local_car), "name": clean_name(nickname)},
	}
	_set_status("лобби открыто. друг подключается по IP ниже")
	roster_changed.emit()
	return true


func join(address: String, port: int) -> bool:
	close_session()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), port)
	if err != OK:
		_set_status("не удалось создать подключение")
		return false
	listen_port = port
	multiplayer.multiplayer_peer = peer
	is_race = false
	_set_status("подключение...")
	return true


func request_start() -> void:
	if not multiplayer.is_server() or is_race:
		return
	if players.is_empty():
		return
	sync_players.rpc(players)
	begin_race.rpc()


func close_session(next_status: String = "") -> void:
	if _suppress:
		return
	_suppress = true
	is_race = false
	players.clear()
	var peer := multiplayer.multiplayer_peer
	if peer != null:
		peer.close()
		multiplayer.multiplayer_peer = null
	_suppress = false
	_set_status(next_status)
	roster_changed.emit()


func _set_status(text: String) -> void:
	status_text = text
	status_changed.emit(text)


func _load_race() -> void:
	if is_race:
		get_tree().change_scene_to_file(RACE_SCENE)


func _return_to_menu() -> void:
	var current := get_tree().current_scene
	if current and current.scene_file_path == MENU_SCENE:
		return
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server():
		return
	if is_race:
		late_kick.rpc_id(id)


func _on_peer_disconnected(id: int) -> void:
	if _suppress:
		return
	players.erase(str(id))
	if multiplayer.is_server():
		sync_players.rpc(players)
	else:
		roster_changed.emit()


func _on_connected_to_server() -> void:
	_set_status("ты в лобби. ждём, пока хост нажмёт «поехали»")
	register_player.rpc_id(1, scene_key(local_car), clean_name(nickname))


func _on_connection_failed() -> void:
	if _suppress:
		return
	close_session("не удалось подключиться. проверь IP, порт и что хост уже создал игру")


func _on_server_disconnected() -> void:
	if _suppress:
		return
	var was_race := is_race
	close_session("хост отключился")
	if was_race:
		_return_to_menu()


@rpc("any_peer", "reliable")
func register_player(car: String, pname: String) -> void:
	if not multiplayer.is_server() or is_race:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0:
		return
	players[str(sender)] = {
		"car": scene_key(car),
		"name": clean_name(pname),
	}
	sync_players.rpc(players)


@rpc("authority", "call_local", "reliable")
func sync_players(data: Dictionary) -> void:
	var normalized := {}
	for key in data.keys():
		normalized[str(key)] = data[key]
	players = normalized
	roster_changed.emit()


@rpc("authority", "call_local", "reliable")
func begin_race() -> void:
	if is_race:
		return
	is_race = true
	Global.selected_map = "clasic"
	_load_race.call_deferred()


@rpc("authority", "reliable")
func late_kick() -> void:
	close_session("гонка уже началась")
