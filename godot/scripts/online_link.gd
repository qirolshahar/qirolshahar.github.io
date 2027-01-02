class_name OnlineLink
extends Node
## The players of one room, joined straight to each other (WebRTC data channels). The game's own meeting server only tells
## who is in the room and passes on the first greetings; if a network blocks direct links, its relay carries them.
## Three channels: what someone is doing right now (fast, a lost one does not matter), what must arrive, and voices.

signal joined(id: String)
signal left(id: String)
signal came(id: String, m: Dictionary)
signal moved(id: String, b: PackedByteArray)
signal heard(id: String, b: PackedByteArray)
signal changed()                                  ## how the connection stands (see say, on)

const HOST := "148-135-209-79.sslip.io"
const MOST := 9                                   ## others in a room
const QUIET := 15.0                               ## seconds without a sign of life: gone
const MAX_TEXT := 6000

class Peer:
	var pc: WebRTCPeerConnection
	var fast: WebRTCDataChannel
	var sure: WebRTCDataChannel
	var talk: WebRTCDataChannel
	var open := false
	var born := 0.0
	var last := 0.0
	var told := false                             ## its description is known: candidates can go in
	var early: Array = []

var me := ""
var room := ""
var on := false                                   ## the meeting server knows us
var say := ""
var peers := {}                                   ## id -> Peer
var tries := {}                                   ## id -> how often it was dialled, when last
var _ice := {}
var _token := ""
var _ws: WebSocketPeer
var _ws_up := false
var _beat := 0.0
var _ask := 0.0
var _ping := 0.0
var _again := 0.0
var _want := ""
var _now := 0.0


static func possible() -> bool:
	return ClassDB.class_exists("WebRTCLibPeerConnection")


static func _base() -> Array:
	var own := OS.get_environment("QS_SERVER")
	return ["http://" + own, "ws://" + own] if own != "" else ["https://" + HOST, "wss://" + HOST]


## the name of a room: small letters and figures
static func clean(code: String) -> String:
	var s := ""
	for c in code.to_lower():
		if c >= "a" and c <= "z" or c >= "0" and c <= "9":
			s += c
	return s.left(12)


func join(code: String) -> void:
	leave()
	_want = clean(code)
	if _want == "" or not possible():
		_tell("Bu qurilmada onlayn oʻynab boʻlmaydi")
		return
	_tell("Ulanmoqda…")
	_boot()


func busy() -> bool:
	return _want != ""


func leave() -> void:
	for id: String in peers.keys():
		_drop(id)
	if _ws:
		if me != "" and room != "":
			_http("/hb", {"r": room, "id": me, "tk": _token, "bye": 1}, Callable())
		_ws.close()
	_ws = null
	_ws_up = false
	on = false
	me = ""
	room = ""
	_want = ""
	_again = 0.0
	tries.clear()
	_tell("")


func _tell(t: String) -> void:
	say = t
	changed.emit()


func _http(path: String, body: Variant, done: Callable) -> void:
	var h := HTTPRequest.new()
	h.timeout = 9.0
	add_child(h)
	h.request_completed.connect(func(res: int, code: int, _hd: PackedStringArray, b: PackedByteArray) -> void:
		h.queue_free()
		if done.is_valid():
			var v: Variant = JSON.parse_string(b.get_string_from_utf8()) if res == HTTPRequest.RESULT_SUCCESS and code == 200 else null
			done.call(v if v is Dictionary else {}))
	var err := h.request(_base()[0] + path) if body == null else h.request(_base()[0] + path, ["Content-Type: text/plain"], HTTPClient.METHOD_POST, JSON.stringify(body))
	if err != OK:
		h.queue_free()
		if done.is_valid():
			done.call({})


## how many play in every room whose name begins so: done.call({room: players})
func lines(start: String, done: Callable) -> void:
	_http("/rooms", null, func(o: Dictionary) -> void:
		var out := {}
		if o.get("rooms") is Dictionary:
			for k: String in o.rooms:
				if k.begins_with(start) and (o.rooms[k] is float or o.rooms[k] is int):
					out[k] = int(o.rooms[k])
		done.call(out))


func _boot() -> void:
	var want := _want
	# (players of this game meet apart from those of the one in the browser, whose city is another)
	_http("/boot?room=gd" + want, null, func(o: Dictionary) -> void:
		if _want != want:
			return
		if not o.has("room"):
			_tell("Serverga ulanib boʻlmadi, qayta urinyapman…")
			_again = 6.0
			return
		room = String(o.room)
		_token = String(o.get("token", ""))
		var servers := [{"urls": ["stun:stun.l.google.com:19302"]}]
		if o.get("turn") is Dictionary:
			servers.append({"urls": [o.turn.stun]})
			servers.append({"urls": o.turn.urls, "username": o.turn.username, "credential": o.turn.credential})
		_ice = {"iceServers": [] if OS.get_environment("QS_SERVER") != "" else servers}
		_dial_server())


func _dial_server() -> void:
	var c := Crypto.new()
	if me == "":
		me = c.generate_random_bytes(12).hex_encode()
	_ws = WebSocketPeer.new()
	_ws_up = false
	if _ws.connect_to_url("%s/peerjs?key=peerjs&id=%s&token=%s" % [_base()[1], me, c.generate_random_bytes(6).hex_encode()]) != OK:
		_ws = null
		_again = 6.0


func _process(dt: float) -> void:
	_now += dt
	if _again > 0.0:
		_again -= dt
		if _again <= 0.0 and _want != "":
			if room == "":
				_boot()
			else:
				_dial_server()
	_server(dt)
	for id: String in peers.keys():
		_poll(id, peers[id])
	_ping -= dt
	if _ping <= 0.0:
		_ping = 3.0
		to_all({"t": "ping"})


func _server(dt: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _ws_up:
				_ws_up = true
				_beat = 5.0
				_ask = 0.0
			while _ws and _ws.get_available_packet_count() > 0:
				var v: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
				if v is Dictionary:
					_from_server(v)
			if _ws == null:
				return
			_beat -= dt
			if _beat <= 0.0:
				_beat = 5.0
				_ws.send_text("{\"type\":\"HEARTBEAT\"}")
			_ask -= dt
			if _ask <= 0.0:
				_ask = 8.0
				_who()
		WebSocketPeer.STATE_CLOSED:
			# (who is linked already stays linked: the server is only the door)
			_ws = null
			_ws_up = false
			if on:
				on = false
				changed.emit()
			if _want != "" and _again <= 0.0:
				_again = 4.0


## who else is in the room? The one with the smaller name calls; the other one only knocks.
func _who() -> void:
	_http("/hb", {"r": room, "id": me, "tk": _token, "bye": 0}, func(o: Dictionary) -> void:
		if not o.get("ids") is Array or me == "":
			return
		for v: Variant in (o.ids as Array).slice(0, 30):
			if v is String and v != me and _is_id(v):
				_meet(v))


static func _is_id(s: String) -> bool:
	return s.length() == 24 and s.is_valid_hex_number()


func _meet(id: String) -> void:
	if peers.has(id) or peers.size() >= MOST:
		return
	var t: Array = tries.get_or_add(id, [0, -99.0])
	if _now - t[1] < minf(4.0 + t[0] * 5.0, 40.0):
		return
	t[0] += 1
	t[1] = _now
	if me < id:
		_make(id).pc.create_offer()
	else:
		_send("CANDIDATE", id, {"knock": 1})


func _send(type: String, to: String, load_: Dictionary) -> void:
	if _ws and _ws_up:
		_ws.send_text(JSON.stringify({"type": type, "dst": to, "payload": load_}))


func _make(id: String) -> Peer:
	var p := Peer.new()
	p.born = _now
	p.last = _now
	p.pc = WebRTCPeerConnection.new()
	p.pc.initialize(_ice)
	p.fast = p.pc.create_data_channel("fast", {"negotiated": true, "id": 1, "ordered": false, "maxRetransmits": 0})
	p.sure = p.pc.create_data_channel("sure", {"negotiated": true, "id": 2, "ordered": true})
	p.talk = p.pc.create_data_channel("talk", {"negotiated": true, "id": 3, "ordered": false, "maxRetransmits": 0})
	p.pc.session_description_created.connect(func(type: String, sdp: String) -> void:
		p.pc.set_local_description(type, sdp)
		_send("OFFER" if type == "offer" else "ANSWER", id, {"sdp": sdp}))
	p.pc.ice_candidate_created.connect(func(media: String, index: int, c: String) -> void:
		_send("CANDIDATE", id, {"m": media, "i": index, "c": c}))
	peers[id] = p
	return p


func _from_server(m: Dictionary) -> void:
	var type := String(m.get("type", ""))
	if type == "OPEN":
		on = true
		_tell("Ulandi")
		return
	if type == "ID-TAKEN":
		me = ""
		_ws.close()
		return
	var id := String(m.get("src", ""))
	if not _is_id(id) or id == me:
		return
	var o: Dictionary = m.payload if m.get("payload") is Dictionary else {}
	match type:
		"OFFER":
			if me < id or not o.get("sdp") is String:
				return
			if peers.has(id):
				_drop(id)
			if peers.size() >= MOST:
				return
			var p := _make(id)
			p.pc.set_remote_description("offer", o.sdp)
			_known(p)
		"ANSWER":
			if peers.has(id) and o.get("sdp") is String and not peers[id].told:
				peers[id].pc.set_remote_description("answer", o.sdp)
				_known(peers[id])
		"CANDIDATE":
			if o.has("knock"):
				if me < id:
					_meet(id)
				return
			if peers.has(id) and o.get("m") is String and o.get("c") is String:
				var c := [String(o.m), int(o.get("i", 0)), String(o.c)]
				if peers[id].told:
					peers[id].pc.add_ice_candidate(c[0], c[1], c[2])
				elif peers[id].early.size() < 60:
					peers[id].early.append(c)
		"EXPIRE":
			if peers.has(id) and not peers[id].open:
				_drop(id)


func _known(p: Peer) -> void:
	p.told = true
	for c: Array in p.early:
		p.pc.add_ice_candidate(c[0], c[1], c[2])
	p.early.clear()


func _poll(id: String, p: Peer) -> void:
	p.pc.poll()
	if not p.open:
		if p.sure.get_ready_state() == WebRTCDataChannel.STATE_OPEN:
			p.open = true
			p.last = _now
			tries.erase(id)
			joined.emit(id)
			changed.emit()
		elif _now - p.born > 22.0 or p.pc.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED]:
			_drop(id)
		return
	while peers.has(id) and p.sure.get_available_packet_count() > 0:
		var b := p.sure.get_packet()
		p.last = _now
		if b.size() > MAX_TEXT:
			continue
		var v: Variant = JSON.parse_string(b.get_string_from_utf8())
		if v is Dictionary and v.get("t") is String and v.t != "ping":
			came.emit(id, v)
	while peers.has(id) and p.fast.get_available_packet_count() > 0:
		p.last = _now
		moved.emit(id, p.fast.get_packet())
	while peers.has(id) and p.talk.get_available_packet_count() > 0:
		p.last = _now
		heard.emit(id, p.talk.get_packet())
	if peers.has(id) and (_now - p.last > QUIET or p.pc.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED]):
		_drop(id)


func _drop(id: String) -> void:
	var p: Peer = peers.get(id)
	if p == null:
		return
	peers.erase(id)
	p.pc.close()
	if p.open:
		left.emit(id)
		changed.emit()


func friends() -> Array:
	return peers.keys().filter(func(id: String) -> bool: return peers[id].open)


func to_one(id: String, m: Dictionary) -> void:
	var p: Peer = peers.get(id)
	if p and p.open:
		p.sure.put_packet(JSON.stringify(m).to_utf8_buffer())


func to_all(m: Dictionary) -> void:
	var b := JSON.stringify(m).to_utf8_buffer()
	for id: String in peers:
		if peers[id].open:
			peers[id].sure.put_packet(b)


func moved_to(id: String, b: PackedByteArray) -> void:
	var p: Peer = peers.get(id)
	if p and p.open and p.fast.get_buffered_amount() < 4000:
		p.fast.put_packet(b)


func talk_to(id: String, b: PackedByteArray) -> void:
	var p: Peer = peers.get(id)
	if p and p.open and p.talk.get_buffered_amount() < 8000:
		p.talk.put_packet(b)
