extends Node3D
# меню та локальна мережа
const PORT := 4242
const BEACON := 4243
var ui := CanvasLayer.new()
var box: Control
var battle: Node3D
var hero := 0
var peers := {}
var wait := -1.0
var udp: PacketPeerUDP
var ear: PacketPeerUDP
var rid := randi()
var searching := 0.0
var label: Label

func _ready():
	add_child(ui)
	multiplayer.peer_connected.connect(func(_id): pass)
	multiplayer.connected_to_server.connect(func(): hello.rpc_id(1, hero))
	multiplayer.server_disconnected.connect(menu)
	multiplayer.peer_disconnected.connect(func(id): peers.erase(id))
	menu()

func screen() -> Control:
	if box: box.queue_free()
	box = ColorRect.new()
	box.color = Color(0.08, 0.16, 0.45)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(box)
	return box

func button(parent, text, pos, size, fn) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func text(parent, t, pos, fs := 24) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_size_override("font_size", fs)
	parent.add_child(l)
	return l

func menu():
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if battle: battle.queue_free(); battle = null
	wait = -1; searching = 0; udp = null; ear = null
	var s := screen()
	text(s, "BRAWLSLAN", Vector2(330, 30), 52)
	text(s, "Боєць: " + Data.HEROES[hero].n, Vector2(380, 180), 30)
	button(s, "Бійці", Vector2(30, 140), Vector2(180, 70), cards)
	button(s, "ГРАТИ з ботами", Vector2(470, 340), Vector2(220, 80), func(): start([hero]))
	button(s, "ОНЛАЙН (Wi-Fi)", Vector2(710, 340), Vector2(220, 80), online)

func cards():
	var s := screen()
	button(s, "< Назад", Vector2(20, 15), Vector2(140, 50), menu)
	for i in Data.HEROES.size():
		var b := button(s, Data.HEROES[i].n, Vector2(40 + i % 4 * 225, 90 + i / 4 * 170), Vector2(205, 150), detail.bind(i))
		b.modulate = Data.HEROES[i].c.lightened(0.35)

func detail(i):
	var s := screen()
	var h = Data.HEROES[i]
	button(s, "< Назад", Vector2(20, 15), Vector2(140, 50), cards)
	text(s, h.n, Vector2(60, 100), 48)
	text(s, h.info, Vector2(60, 180))
	text(s, "Здоров'я: %d\nШкода: %d\nУльта: %s" % [h.hp, h.dmg, h.ult], Vector2(60, 230))
	button(s, "ВИБРАТИ", Vector2(660, 330), Vector2(260, 80), func(): hero = i; menu())

func online():
	var s := screen()
	label = text(s, "Шукаю гру...", Vector2(300, 180), 30)
	button(s, "Скасувати", Vector2(380, 320), Vector2(200, 60), menu)
	udp = PacketPeerUDP.new()
	udp.bind(BEACON)
	searching = 2.5

func host():
	ear = udp  # слухаємо далі: два хости мають знайти один одного
	udp = PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	udp.set_dest_address("255.255.255.255", BEACON)
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, 5) != OK: menu(); return
	multiplayer.multiplayer_peer = p
	peers = {}
	wait = 20.0

func _process(dt):
	if searching > 0:
		searching -= dt
		var msg := udp.get_packet().get_string_from_utf8() if udp.get_available_packet_count() > 0 else ""
		if msg.begins_with("brawlslan:"): join(udp.get_packet_ip())
		elif searching <= 0: host()
	elif wait > 0:
		wait -= dt
		label.text = "Чекаю гравців: %d с  (знайдено %d)" % [ceil(wait), peers.size()]
		udp.put_packet(("brawlslan:%d" % rid).to_utf8_buffer())
		while ear and ear.get_available_packet_count() > 0:
			var msg := ear.get_packet().get_string_from_utf8()
			if peers.is_empty() and msg.begins_with("brawlslan:") and int(msg.get_slice(":", 1)) < rid:
				wait = -1
				multiplayer.multiplayer_peer.close()
				join(ear.get_packet_ip())
				return
		if wait <= 0:
			udp.close()
			if ear: ear.close()
			multiplayer.multiplayer_peer.refuse_new_connections = true
			var ids := peers.keys()
			var list := [hero]
			for id in ids: list.append(peers[id])
			while list.size() < 6: list.append(randi() % 8)
			for k in ids.size(): begin.rpc_id(ids[k], list, k + 1)
			start(list, 0, ids)

func join(ip: String):
	searching = 0
	var p := ENetMultiplayerPeer.new()
	p.create_client(ip, PORT)
	multiplayer.multiplayer_peer = p
	udp.close()
	if ear: ear.close()
	label.text = "Знайшов! Чекаємо початку..."

@rpc("any_peer", "reliable")
func hello(h):
	if multiplayer.is_server() and wait > 0: peers[multiplayer.get_remote_sender_id()] = clampi(h, 0, 7)

@rpc("authority", "reliable")
func begin(list, mine):
	start(list, mine)

func start(list: Array, mine := 0, ids := []):
	if box: box.queue_free(); box = null
	while list.size() < 6: list.append(randi() % 8)
	battle = preload("res://battle.gd").new()
	battle.name = "Battle"
	add_child(battle)
	battle.setup(list, mine, ids, self)
