extends Node3D
# бій: уся шкода рахується на хості
var units := []
var things := []
var me := 0
var ids := []
var app
var cam := Camera3D.new()
var hud := Label.new()
var sticks := [{}, {}, {}]
var pad := Control.new()
var tick := 0.0
var over := false
var walls := [Rect2(-1.5, -1.5, 3, 3), Rect2(6, 5, 5, 2), Rect2(-11, -7, 5, 2), Rect2(7, -10, 2, 5), Rect2(-9, 5, 2, 5)]

func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if c.a < 1: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func part(mesh: Mesh, c: Color, pos: Vector3, parent: Node = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat(c)
	m.position = pos
	parent.add_child(m)
	return m

func cube(x, y, z) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b
func ball(r) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2; return s
func cyl(top, bottom, h) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = top; c.bottom_radius = bottom; c.height = h; return c

func setup(list, mine, remote, main):
	me = mine; ids = remote; app = main
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("24583a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(env)
	add_child(cam)
	cam.fov = 46
	sun.light_energy = 0.55
	for x in range(-9, 9):
		for z in range(-9, 9):
			part(cube(2, 1, 2), Color("d9b26f") if (x + z) % 2 else Color("cfa45f"), Vector3(x * 2 + 1, -0.5, z * 2 + 1))
	for w in walls:
		part(cube(w.size.x, 1.5, w.size.y), Color("a8543a"), Vector3(w.get_center().x, 0.75, w.get_center().y))
	var spawns = [Vector3(0,0,15), Vector3(0,0,-15), Vector3(-15,0,0), Vector3(15,0,0), Vector3(-14,0,14), Vector3(14,0,-14)]
	for i in list.size(): spawn(i, list[i], spawns[i])
	var layer := CanvasLayer.new()
	add_child(layer)
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(draw_pad)
	layer.add_child(pad)
	hud.position = Vector2(380, 10)
	hud.add_theme_font_size_override("font_size", 24)
	layer.add_child(hud)
	app.button(layer, "Вийти", Vector2(10, 10), Vector2(100, 44), app.menu)

func spawn(i, h, pos):
	var d = Data.HEROES[h]
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	part(cyl(0.45, 0.65 if d.kind == "punch" else 0.55, 1.0), d.c, Vector3(0, 0.7, 0), n)
	part(ball(0.45), Color("ffd3a8"), Vector3(0, 1.55, 0), n)
	part(cyl(0.0 if h in [2, 4, 5] else 0.35, 0.55, 0.45), d.c.darkened(0.3), Vector3(0, 2.0, 0), n)
	for s in [-1, 1]:
		part(ball(0.09), Color.BLACK, Vector3(s * 0.17, 1.65, 0.42), n)
		part(ball(0.34 if d.kind == "punch" else 0.17), d.c, Vector3(s * 0.7, 0.8, 0.15), n)
	var bar := Label3D.new()
	bar.position.y = 2.9
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.no_depth_test = true
	bar.font_size = 64
	bar.pixel_size = 0.011
	bar.outline_size = 16
	bar.modulate = Color.GREEN if i == me else Color.TOMATO
	n.add_child(bar)
	units.append({i=i, d=d, n=n, bar=bar, hp=float(d.hp), ammo=3.0, sup=0.0, cd=0.0, ice=0.0, hide=0.0, move=Vector2.ZERO, think=0.0})

func human(i) -> bool:
	return i == me or (multiplayer.is_server() and i >= 1 and i <= ids.size())

func authority() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer or multiplayer.is_server()

func blocked(p: Vector3) -> bool:
	if absf(p.x) > 17.5 or absf(p.z) > 17.5: return true
	for w in walls:
		if w.grow(0.5).has_point(Vector2(p.x, p.z)): return true
	return false

# ---- атаки ----
func nearest(u):
	var best = null
	for o in units:
		if o != u and o.hp > 0 and o.hide <= 0 and (best == null or u.n.position.distance_to(o.n.position) < u.n.position.distance_to(best.n.position)): best = o
	return best

func request(i, a: float, dist: float, super_: bool):
	var u = units[i]
	if u.hp <= 0 or u.ice > 0 or over: return
	if super_:
		if u.sup < 1: return
		u.sup = 0.0
	else:
		if u.ammo < 1 or u.cd > 0: return
		u.ammo -= 1; u.cd = 0.45
	if ids.size() > 0: attack.rpc(i, a, dist, super_)
	attack(i, a, dist, super_)

func thing(node, u, o: Dictionary):
	o.merge({node=node, u=u, t=0.0, life=0.6, vel=Vector3.ZERO, dmg=0.0, r=0.8, hit={}})
	things.append(o)

@rpc("authority", "reliable")
func attack(i, a, dist, super_):
	var u = units[i]
	var d = u.d
	var p: Vector3 = u.n.position
	var dir := Vector3(sin(a), 0, cos(a))
	u.n.rotation.y = a
	u.hide = 0.0
	match d.kind:
		"gun":
			for k in (16 if super_ else 3):
				var v := dir.rotated(Vector3.UP, k * TAU / 16 if super_ else (k - 1) * 0.09)
				shoot(u, part(cube(0.14, 0.14, 0.6), Color.YELLOW, p + Vector3.UP), v, d.dmg, d.range)
		"punch":
			if super_: lob(u, part(ball(0.1), d.c, p), p + dir * clampf(dist, 3, 9), 3.0, 1500, "leap")
			else:
				var fist := part(ball(0.55), d.c, p + Vector3.UP)
				shoot(u, fist, dir, d.dmg, d.range, 1.2)
		"needle":
			var m := part(cyl(0.0, 0.45 if super_ else 0.14, 2.6 if super_ else 1.6), Color("e5c8ff"), p + Vector3.UP)
			m.rotation = Vector3(PI / 2, a, 0)
			shoot(u, m, dir, 2200 if super_ else d.dmg, 22 if super_ else d.range, 1.0 if super_ else 0.8, super_)
		"blade":
			if super_: u.hide = 5.0; return
			for k in [-1, 0, 1]:
				var m := part(cube(0.9, 0.06, 0.16), Color("d8e0ee"), p + Vector3.UP)
				shoot(u, m, dir.rotated(Vector3.UP, k * 0.22), d.dmg, d.range)
				things[-1].spin = true
		"frost":
			var full: bool = super_
			var reach: float = 9.0 if full else d.range
			for k in (36 if full else 11):
				var v := dir.rotated(Vector3.UP, k * TAU / 36 if full else (k - 5) * 0.12)
				var m := part(cyl(0.0, 0.3, 1.0), Color(0.75, 0.95, 1, 0.85), p + Vector3(0, 0.5, 0))
				thing(m, u, {kind="ice", vel=v * 12, life=reach / 12})
			for o in units:
				var to: Vector3 = o.n.position - p
				if o != u and to.length() < reach and (full or dir.angle_to(to) < 0.7):
					if full: o.ice = 2.5
					hurt(o, d.dmg, u, not full)
		_:
			var target := p + dir * clampf(dist, 2, d.range)
			if d.kind == "flask" and super_:
				pool(u, p, 4.0, Color(0.3, 1, 0.5, 0.4), -900)
				return
			for k in (3 if super_ and d.kind == "molotov" else 1):
				var m: MeshInstance3D
				if d.kind == "bomb": m = part(ball(0.7 if super_ else 0.35), Color("222222"), p)
				else: m = part(cyl(0.1, 0.25, 0.6), Color("3f9b45") if d.kind == "molotov" else Color("45ffd0"), p)
				lob(u, m, target + dir.rotated(Vector3.UP, PI / 2) * (k - 1 if super_ and d.kind == "molotov" else 0) * 3.5, 4.0 if super_ and d.kind == "bomb" else 2.2, d.dmg * (2.5 if super_ and d.kind == "bomb" else 1.0), d.kind)

func shoot(u, node, dir, dmg, reach, r := 0.8, pierce := false):
	thing(node, u, {kind="shot", vel=dir * 17, life=reach / 17.0, dmg=dmg, r=r, pierce=pierce})

func lob(u, node, to, r, dmg, what):
	thing(node, u, {kind="lob", from=u.n.position, to=to, life=0.7, r=r, dmg=dmg, what=what})

func pool(u, p, r, color, dps):
	var m := part(cyl(r, r, 0.08), color, Vector3(p.x, 0.06, p.z))
	thing(m, u, {kind="pool", life=3.5, r=r, dmg=dps})

func land(t):
	var p: Vector3 = t.to
	for k in 18:
		var m := part(cube(0.2, 0.2, 0.2), Color("ff7a00") if t.what != "leap" else Color("8a5a2b"), p + Vector3(0, 0.3, 0))
		thing(m, t.u, {kind="bit", vel=Vector3(randf_range(-6, 6), randf_range(2, 8), randf_range(-6, 6))})
	if t.what == "molotov": pool(t.u, p, t.r, Color(1, 0.4, 0, 0.6), t.dmg)
	else:
		for o in units:
			if o != t.u and o.n.position.distance_to(p) < t.r: hurt(o, t.dmg, t.u, t.what != "leap")
	if t.what == "leap" and not blocked(p): t.u.n.position = p

func hurt(o, amount, by, charge := true):
	if not authority() or o.hp <= 0 or over: return
	o.hp = minf(o.d.hp, o.hp - amount)
	if charge and amount > 0: by.sup = minf(1, by.sup + amount / 3000.0)

# ---- цикл ----
func _process(dt):
	for t in things.duplicate():
		t.t += dt
		var n: MeshInstance3D = t.node
		match t.kind:
			"shot", "ice", "bit":
				if t.kind == "bit": t.vel.y -= 20 * dt
				n.position += t.vel * dt
				if t.get("spin", false): n.rotate_y(20 * dt)
				if t.kind == "shot":
					for o in units:
						if o != t.u and o.hp > 0 and not t.hit.has(o.i) and Vector2(o.n.position.x - n.position.x, o.n.position.z - n.position.z).length() < t.r:
							t.hit[o.i] = true
							hurt(o, t.dmg, t.u)
							if not t.pierce: t.t = t.life
					if not t.pierce and blocked(n.position): t.t = t.life
			"lob":
				var q: float = minf(1, t.t / t.life)
				n.position = t.from.lerp(t.to, q) + Vector3(0, sin(q * PI) * 5, 0)
				n.rotate_x(12 * dt)
				if t.what == "leap": t.u.n.position = n.position
			"pool":
				for o in units:
					if (o != t.u) == (t.dmg > 0) and o.n.position.distance_to(Vector3(n.position.x, 0, n.position.z)) < t.r: hurt(o, t.dmg * dt, t.u, false)
				if t.dmg > 0 and randf() < dt * 30:
					var f := part(cyl(0.0, 0.2, 0.7), Color("ffb300"), n.position + Vector3(randf_range(-1.5, 1.5), 0.3, randf_range(-1.5, 1.5)))
					thing(f, t.u, {kind="bit", vel=Vector3(0, 7, 0), life=0.3})
		if t.t >= t.life:
			if t.kind == "lob": land(t)
			n.queue_free()
			things.erase(t)
	for u in units:
		u.cd -= dt; u.ice -= dt; u.hide -= dt
		u.ammo = minf(3, u.ammo + dt * 0.7)
		var leaping := things.any(func(t): return t.kind == "lob" and t.what == "leap" and t.u == u)
		if u.i == me: u.move = sticks[0].get("v", Vector2.ZERO)
		elif authority() and not human(u.i): bot(u, dt)
		if u.hp > 0 and u.ice <= 0 and not leaping and u.move.length() > 0.1:
			var step: Vector3 = Vector3(u.move.x, 0, u.move.y) * 6.0 * dt * (1.0 if human(u.i) else 0.7)
			if authority() or u.i == me:
				if not blocked(u.n.position + Vector3(step.x, 0, 0)): u.n.position.x += step.x
				if not blocked(u.n.position + Vector3(0, 0, step.z)): u.n.position.z += step.z
				u.n.rotation.y = atan2(step.x, step.z)
		u.n.visible = u.hp > 0 and (u.hide <= 0 or u.i == me)
		u.bar.text = "%d\n%s" % [ceil(u.hp), "▮".repeat(int(u.ammo)) if u.i == me else ""]
	var mine = units[me]
	cam.position = mine.n.position * Vector3(1, 0, 1) + Vector3(0, 17, 11)
	cam.rotation_degrees.x = -57
	var alive := units.filter(func(u): return u.hp > 0)
	over = mine.hp <= 0 or alive.size() <= 1
	hud.text = ("ПЕРЕМОГА!" if mine.hp > 0 else "ПОРАЗКА") if over else "Живих: %d" % alive.size()
	pad.queue_redraw()
	if ids.size() > 0 or not authority():
		tick += dt
		if tick > 0.05:
			tick = 0
			if authority():
				sync.rpc(units.map(func(u): return [u.n.position, u.n.rotation.y, u.hp, u.sup, u.ice, u.hide]))
			else: client_move.rpc_id(1, mine.n.position, mine.n.rotation.y, mine.move)

func bot(u, dt):
	var t = nearest(u)
	if t == null or u.hp <= 0: u.move = Vector2.ZERO; return
	var to: Vector3 = t.n.position - u.n.position
	u.think -= dt
	if u.think <= 0:
		u.think = randf_range(0.4, 1.0)
		var v := Vector2(to.x, to.z).normalized()
		u.move = v if to.length() > u.d.range * 0.8 else v.rotated(PI / 2 * [-1, 1].pick_random())
	if to.length() < u.d.range and randf() < dt * 1.3:
		request(u.i, atan2(to.x, to.z), to.length(), u.sup >= 1)

@rpc("authority", "unreliable_ordered")
func sync(state):
	for i in state.size():
		var u = units[i]
		var s = state[i]
		if i != me or u.n.position.distance_to(s[0]) > 2.5:
			u.n.position = s[0]
			if i != me: u.n.rotation.y = s[1]
		u.hp = s[2]; u.sup = s[3]; u.ice = s[4]; u.hide = s[5]

@rpc("any_peer", "unreliable_ordered")
func client_move(p, r, v):
	var i := ids.find(multiplayer.get_remote_sender_id()) + 1
	if i < 1 or units[i].hp <= 0 or units[i].ice > 0: return
	if units[i].n.position.distance_to(p) < 3 and not blocked(p):
		units[i].n.position = p
		units[i].n.rotation.y = r

@rpc("any_peer", "reliable")
func client_attack(a, dist, super_):
	var i := ids.find(multiplayer.get_remote_sender_id()) + 1
	if i >= 1: request(i, a, dist, super_)

# ---- джойстики ----
func home(k) -> Vector2:
	var s := pad.size
	return [Vector2(130, s.y - 120), Vector2(s.x - 110, s.y - 100), Vector2(s.x - 260, s.y - 80)][k]

func draw_pad():
	for k in 3:
		var c: Vector2 = home(k)
		var ready: bool = units[me].sup >= 1
		pad.draw_circle(c, 70, Color(0, 0, 0, 0.3))
		pad.draw_circle(c + sticks[k].get("v", Vector2.ZERO) * 45, 34, [Color(1, 1, 1, 0.7), Color("e8343f"), Color("ffb300") if ready else Color.GRAY][k])
		if k > 0: pad.draw_string(ThemeDB.fallback_font, c + Vector2(-50, -76), ["", "АТАКА", "УЛЬТА"][k], HORIZONTAL_ALIGNMENT_CENTER, 100, 18)

func _input(e):
	if e is InputEventScreenTouch:
		var p: Vector2 = e.position
		if e.pressed:
			for k in 3:
				if p.distance_to(home(k)) < 90: sticks[k] = {f=e.index, v=Vector2.ZERO, far=0.0}
		else:
			for k in 3:
				if sticks[k].get("f", -1) != e.index: continue
				if k > 0: release(k, sticks[k])
				sticks[k] = {}
	elif e is InputEventScreenDrag:
		for k in 3:
			if sticks[k].get("f", -1) == e.index:
				sticks[k].v = ((e.position - home(k)) / 60.0).limit_length(1)
				sticks[k].far = maxf(sticks[k].far, sticks[k].v.length())

func release(k, s):
	var u = units[me]
	var v: Vector2 = s.v
	var a: float = u.n.rotation.y
	var dist: float = u.d.range * v.length()
	if v.length() > 0.3: a = atan2(v.x, v.y)
	elif s.far > 0.5: return
	else:
		var t = nearest(u)
		if t:
			var to: Vector3 = t.n.position - u.n.position
			a = atan2(to.x, to.z); dist = to.length()
	if authority(): request(me, a, dist, k == 2)
	else: client_attack.rpc_id(1, a, dist, k == 2)
