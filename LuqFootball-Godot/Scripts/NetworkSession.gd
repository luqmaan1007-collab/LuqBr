extends Node

signal status_changed(message: String)

const DEFAULT_PORT := 2456
const MAX_PLAYERS := 2

var peer: ENetMultiplayerPeer
var status := "Offline"

func _ready() -> void:
    multiplayer.peer_connected.connect(_on_peer_connected)
    multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    multiplayer.connected_to_server.connect(_on_connected)
    multiplayer.connection_failed.connect(_on_connection_failed)
    multiplayer.server_disconnected.connect(_on_server_disconnected)

func host_game(port: int = DEFAULT_PORT) -> Error:
    close_session()
    peer = ENetMultiplayerPeer.new()
    var error := peer.create_server(port, MAX_PLAYERS - 1)
    if error != OK:
        _set_status("Host failed: %s" % error_string(error))
        return error
    multiplayer.multiplayer_peer = peer
    _set_status("Hosting on UDP %d — waiting for opponent" % port)
    return OK

func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
    close_session()
    if address.strip_edges().is_empty():
        _set_status("Enter the host IP address")
        return ERR_INVALID_PARAMETER
    peer = ENetMultiplayerPeer.new()
    var error := peer.create_client(address.strip_edges(), port)
    if error != OK:
        _set_status("Join failed: %s" % error_string(error))
        return error
    multiplayer.multiplayer_peer = peer
    _set_status("Connecting to %s:%d..." % [address, port])
    return OK

func close_session() -> void:
    if multiplayer.multiplayer_peer != null:
        multiplayer.multiplayer_peer.close()
    multiplayer.multiplayer_peer = null
    peer = null
    _set_status("Offline")

func is_online() -> bool:
    if multiplayer.multiplayer_peer == null:
        return false
    if multiplayer.is_server():
        return multiplayer.get_peers().size() > 0
    return multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func is_host() -> bool:
    return multiplayer.is_server() and multiplayer.multiplayer_peer != null

func _set_status(value: String) -> void:
    status = value
    status_changed.emit(status)

func _on_peer_connected(id: int) -> void:
    _set_status("Opponent connected (peer %d)" % id)

func _on_peer_disconnected(_id: int) -> void:
    _set_status("Opponent disconnected")

func _on_connected() -> void:
    _set_status("Connected to host")

func _on_connection_failed() -> void:
    _set_status("Connection failed — check IP and UDP port 2456")

func _on_server_disconnected() -> void:
    _set_status("Host disconnected")
    close_session()
