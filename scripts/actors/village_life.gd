class_name VillageLife
extends Node3D
## Tagesablauf eines Ortes: Arbeit, Spiel und Besuch am Tag, Feuer am Abend, nachts Ruhe.
## Rechnet nur, wenn der Wagen in der Nähe ist.

const REACH := 270.0
const DAWN := 5.8
const DUSK := 17.7
const NIGHT := 21.4
const CELL := 0.75
const NOWHERE := Vector2i(9999, 9999)
const HALF := 84              ## Felder je Richtung

enum { DAY, EVENING, SLEEP }

var place: Settlement
var world: WorldGen
var folk: Array[Dictionary] = []
var goals := 0                ## Tore beim Fußball, für Tests
var awake := false
var _rng := RandomNumberGenerator.new()
var _taken: Array[Dictionary] = []      ## Arbeitsplätze: p, r
var _doors: Array[Vector3] = []
var _sights: Array[Vector3] = []        ## was Touristen fotografieren
var _fire := Vector3.INF
var _light := OmniLight3D.new()
var _flames: Node3D
var _smoke: Array[GPUParticles3D] = []
var _part := DAY
var _t := 0.0
var _pound := 0.0
var _pound_at := Vector3.INF            ## wo gerade gestampft wird
var _beat := 0
var _crackle: AudioStreamPlayer3D
var feast := 0.0                        ## Sekunden, die noch gefeiert wird
var _grid := AStarGrid2D.new()
# Fußball
var _pitch := Vector3.INF
var _pitch_x := Vector3.RIGHT
var _ball := MeshInstance3D.new()
var _bp := Vector3.ZERO
var _bv := Vector3.ZERO
var _joy := 0.0
# Fangen
var _tag := Vector3.INF
var _it := 0
var _tag_wait := 0.0
# Seilspringen
var _rope := MeshInstance3D.new()
var _rope_at := Vector3.INF
var _rope_ph := 0.0
# Reisegruppe
var _tour := Vector3.INF
var _tour_i := 0
var _tour_t := 0.0
var _flash := OmniLight3D.new()


func setup(s: Settlement) -> void:
	place = s
	world = s.world
	_rng.seed = hash([world.seed_value, s.info.id, "leben"])
	for q: Vector3 in [s.board_pos, s.yard_pos]:
		_taken.append({"p": q, "r": 3.4})
	_doors.assign(s.doors)
	if _doors.is_empty():
		_doors.append(s.info.pos + Vector3(8, 0, 8))
	match s.info.kind:
		"village":
			_village()
		"garage":
			_staff_garage()
		"fuel":
			_staff_fuel()
		"clinic":
			_staff_clinic()
		"ranger":
			_staff_ranger()
	_flash.light_color = Color(0.92, 0.96, 1.0)
	_flash.omni_range = 7.0
	_flash.light_energy = 0.0
	add_child(_flash)
	_make_grid()
	add_to_group("village_life")
	Game.honked.connect(_hear)
	_settle()


## Hupe: Kinder laufen herbei, wer Zeit hat, winkt
func _hear(from: Vector3) -> void:
	if not awake or _part != DAY:
		return
	for p in folk:
		var d := WorldGen.flat_dist(p.pos, from)
		if p["in"] or d > 45.0:
			continue
		if p.kid:
			p.cool = 0.0
		elif d < 25.0:
			p.wave = maxf(p.wave, 2.5)
			p.cool = maxf(p.cool, 8.0)


# --- Aufbau -------------------------------------------------------------------

func _add(sd: int, role: String, job: String, plan: Array = []) -> Dictionary:
	var f := Figure.new()
	f.setup(sd, role)
	add_child(f)
	var p := {"f": f, "job": job, "plan": plan, "i": _rng.randi() % maxi(plan.size(), 1), "t": _rng.randf_range(1.0, 8.0), "pos": place.info.pos, "yaw": _rng.randf() * TAU, "v": 0.0,
		"home": _doors[folk.size() % _doors.size()], "kid": f.sp.kid, "seat": -1, "n": folk.size(), "side": 1.0, "stuck": 0.0, "greet": 0.0, "cool": _rng.randf() * 10.0, "wave": 0.0, "kick": 0.0, "in": false, "off": Vector3.ZERO, "act": "idle", "at": Vector3.INF}
	folk.append(p)
	return p


func _step(at: Vector3, face: Vector3, act: String, dmin: float, dmax: float, hand := "", walk_hand := "", walk_head := "", head := "") -> Dictionary:
	at += place.push(at, 0.35)      # nie in einer Hauswand arbeiten
	at = world.ground(at.x, at.z)
	return {"at": at, "face": face, "act": act, "d0": dmin, "d1": dmax, "hand": hand, "wh": walk_hand, "wo": walk_head, "head": head}


## Freie Stelle mit Abstand zu Piste, Gebäuden und anderen Arbeitsplätzen
func _spot(rmin: float, rmax: float, r: float) -> Vector3:
	var c: Vector3 = place.info.pos
	for t in 140:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(rmin, rmax)
		var p := world.ground(c.x + cos(a) * d, c.z + sin(a) * d)
		if world.road_dist(p.x, p.z) < r + 3.2 or world.slope_at(p.x, p.z) > 0.22 or place.clearance(p) < r:
			continue
		var ok := true
		for q in _taken:
			if WorldGen.flat_dist(q.p, p) < r + float(q.r):
				ok = false
				break
		if ok:
			_taken.append({"p": p, "r": r})
			return p
	return Vector3.INF


func _beside(p: Vector3, a: float, d: float) -> Vector3:
	return world.ground(p.x + cos(a) * d, p.z + sin(a) * d)


func _village() -> void:
	var k := place._k
	var fine := place._n             # Feinheiten, nur aus der Nähe zu sehen
	var seed0 := int(place.info.id) * 7
	var c: Vector3 = place.info.pos
	# Treffpunkt am Abend
	_fire = _spot(9.0, 24.0, 3.8)
	if _fire != Vector3.INF:
		place._place(_fire, 0.0)
		for i in 10:
			k.blob(Vector3(cos(TAU * i / 10.0) * .62, .05, sin(TAU * i / 10.0) * .62), Vector3(.17, .14, .17), Color(0.46, 0.42, 0.39), 6, 4, 0.1, i)
		Campfire.sticks(fine)
		for i in 5:
			var a := TAU * i / 5.0 + 0.3
			place._place(_beside(_fire, a, 3.45), -a)
			k.cyl(Vector3(0, .14, -.75), Vector3(0, .14, .75), .15, .14, Models.WOOD.lightened(0.05), 8, Models.WOOD.lightened(0.35))
			fine.cyl(Vector3(0, .14, -.762), Vector3(0, .14, .762), .09, .085, Models.WOOD.lightened(0.22), 7)
			fine.cyl(Vector3(.06, .22, .3 - .1 * i), Vector3(.16, .36, .34 - .1 * i), .035, .03, Models.WOOD, 5, Models.WOOD.lightened(0.35))
			for q: float in [-.45, .45]:
				fine.blob(Vector3(.13, .03, q), Vector3(.10, .08, .12), Color(0.50, 0.44, 0.39), 5, 3, 0.1, i)
		_flames = make_flames()
		_flames.position = _fire
		add_child(_flames)
		_light.light_color = Color(1.0, 0.56, 0.22)
		_light.omni_range = 15.0
		_light.position = _fire + Vector3(0, 1.1, 0)
		_light.light_energy = 0.0
		add_child(_light)
	# Mörser: zwei Frauen stampfen im Wechsel
	var m := _spot(12.0, 32.0, 1.9)
	if m != Vector3.INF:
		place._place(m, 0.0)
		k.cyl(Vector3.ZERO, Vector3(0, .12, 0), .20, .15, Models.WOOD, 10)
		k.cyl(Vector3(0, .12, 0), Vector3(0, .58, 0), .15, .24, Models.WOOD.lightened(0.06), 10, Color(0.93, 0.86, 0.62))
		fine.band(Vector3(0, .56, 0), Vector3(0, .60, 0), .245, .25, Models.WOOD.lightened(0.18), 10)
		fine.band(Vector3(0, .60, 0), Vector3(0, .60, 0), .25, .20, Models.WOOD.lightened(0.26), 10)
		for y: float in [.24, .40]:
			fine.band(Vector3(0, y, 0), Vector3(0, y + .035, 0), .19 + (y - .24) * .2, .197 + (y - .24) * .2, Models.WOOD.darkened(0.2), 10)
		Buildings.stamp(fine, "basket", Buildings.at(.62, 0, -.62, 0.0, 0.9))
		Buildings.stamp(fine, "sacks", Buildings.at(-.85, 0, .75, 0.6, 0.6))
		place._cyl_solid(.22, .55)
		_sights.append(m)
		for i in 2:
			var a := PI * i + 0.4
			_add(seed0 + 4 + i * 3, "woman", "pound", [_step(_beside(m, a, .72), m, "pound", 60.0, 120.0, "pestle"), _step(_beside(m, a, 1.2), _beside(m, a + PI, 1.2), "talk", 6.0, 12.0, "")])
	# Kochstelle
	var pot := _spot(12.0, 34.0, 1.9)
	if pot != Vector3.INF:
		place._place(pot, 0.0)
		for i in 3:
			k.blob(Vector3(cos(TAU * i / 3.0) * .30, .08, sin(TAU * i / 3.0) * .30), Vector3(.12, .13, .12), Color(0.42, 0.39, 0.37), 6, 4, 0.1, i)
		k.blob(Vector3(0, .38, 0), Vector3(.31, .24, .31), Color(0.17, 0.16, 0.16), 11, 6, 0.0)
		k.cyl(Vector3(0, .53, 0), Vector3(0, .60, 0), .25, .28, Color(0.22, 0.21, 0.20), 12, Color(0.82, 0.62, 0.34))
		k.blob(Vector3(0, .10, 0), Vector3(.15, .13, .15), Color(1.0, 0.50, 0.14), 6, 4, 0.15, 3)
		for sx: float in [-1.0, 1.0]:
			fine.ring(Vector3(sx * .30, .46, 0), Vector3(1, .4, 0).normalized(), .06, .012, Color(0.24, 0.23, 0.22), 8, 3)
		for i in 5:
			var pa := i * 1.257 + 0.5
			fine.cyl(Vector3(cos(pa) * .52, .04, sin(pa) * .52), Vector3(cos(pa) * .14, .09, sin(pa) * .14), .045, .04, Models.WOOD.darkened(0.1), 5, Models.WOOD.lightened(0.3))
		Buildings.stamp(fine, "jugs", Buildings.at(-.95, 0, -.75, 0.4, 0.85))
		Buildings.stamp(fine, "stool", Buildings.at(.20, 0, 1.15))
		place._cyl_solid(.32, .6)
		var sm := Camp._smoke()
		var pm := sm.process_material as ParticleProcessMaterial
		var gr := Gradient.new()
		gr.set_color(0, Color(0.74, 0.72, 0.70, 0.34))
		gr.set_color(1, Color(0.82, 0.81, 0.80, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = gr
		pm.color_ramp = gt
		sm.amount = 22
		sm.lifetime = 7.0
		sm.preprocess = 7.0
		sm.position = pot + Vector3(0, .6, 0)
		sm.scale = Vector3.ONE * 0.5
		sm.visibility_range_end = 320.0
		add_child(sm)
		_smoke.append(sm)
		var door := _near_door(pot)
		_add(seed0 + 1, "woman", "work", [_step(_beside(pot, 1.0, .82), pot, "stir", 18.0, 34.0, "ladle"), _step(door, door + (door - c), "stoop", 2.0, 3.5, "", "", "basket"), _step(_beside(pot, 2.6, .85), pot, "stoop", 2.0, 3.0, "", "", "basket")])
		_add(seed0 + 2, "woman", "work", [_step(_spot_out(), c, "stoop", 4.0, 6.0), _step(_beside(pot, 4.0, 1.25), pot, "stoop", 2.0, 3.0, "", "", "wood"), _step(_beside(pot, 5.0, 1.3), pot, "talk", 6.0, 12.0)])
	# Brunnen: Wasser holen
	if place.well != Vector3.INF:
		_sights.append(place.well)
		for i in 2:
			var door := _doors[(i * 3 + 1) % _doors.size()]
			_add(seed0 + 6 + i * 5, "woman", "work", [_step(_beside(place.well, 0.4 + i * 2.6, 1.55), place.well, "draw", 7.0, 11.0, "", "", "jug"), _step(door, door + (door - c), "stoop", 2.5, 4.0, "", "", "jug"), _step(_beside(door, i * 2.0, 1.4), c, "idle", 3.0, 6.0)])
	# Garten
	var g := _spot(20.0, 40.0, 4.2)
	if g != Vector3.INF:
		var ax := place._face(g)
		place._place(g, ax)
		var xf := place._k.xf
		for r in 4:
			var x := (r - 1.5) * 1.35
			k.frustum(Vector3(x, -.05, 0), Vector2(.75, 6.0), Vector2(.40, 5.6), .20, Color(0.46, 0.27, 0.17))
			for j in 7:
				var z := -2.5 + j * .84
				if r % 2 == 0:
					var hh := 1.0 + .35 * fposmod(j * .618 + r * .3, 1.0)
					k.cyl(Vector3(x, .1, z), Vector3(x, hh, z), .022, .014, Color(0.42, 0.56, 0.20), 5)
					for l in 4:
						var la := l * 1.57 + j
						var y := .3 + l * hh * .19
						k.quad_n(Vector3(x, y, z), Vector3(x + cos(la) * .26, y + .16, z + sin(la) * .26), Vector3(x + cos(la) * .44, y - .02, z + sin(la) * .44), Vector3(x + cos(la + .3) * .24, y + .08, z + sin(la + .3) * .24), Color(0.46, 0.62, 0.22), Vector3.UP)
				else:
					k.blob(Vector3(x, .20, z), Vector3(.17, .13, .17), Color(0.34, 0.54, 0.25), 7, 4, 0.14, j + r)
					for l in 6:
						var la := l * 1.047 + j
						var le := Vector3(cos(la), 0, sin(la))
						var ls := Vector3(-le.z, 0, le.x) * .10
						fine.quad_n(Vector3(x, .16, z) + le * .08, Vector3(x, .24, z) + le * .20 + ls, Vector3(x, .17, z) + le * .33, Vector3(x, .24, z) + le * .20 - ls, Color(0.42, 0.63, 0.30).lightened(.05 * (l % 2)), Vector3.UP)
		# Maiskolben, Beetrand und Vogelscheuche
		for r: int in [0, 2]:
			for j in 7:
				var x := (r - 1.5) * 1.35
				var z := -2.5 + j * .84
				var hh := 1.0 + .35 * fposmod(j * .618 + r * .3, 1.0)
				fine.cyl(Vector3(x + .03, hh * .52, z), Vector3(x + .10, hh * .52 + .20, z + .02), .035, .02, Color(0.90, 0.72, 0.26), 5)
				for l in 3:
					fine.tri_n(Vector3(x - .012, hh - .02, z), Vector3(x + .012, hh - .02, z), Vector3(x + cos(l * 2.1) * .09, hh + .16, z + sin(l * 2.1) * .09), Color(0.80, 0.66, 0.36), Vector3(cos(l * 2.1 + 1.0), .4, sin(l * 2.1 + 1.0)))
		var rag: Color = Models.CLOTHS[int(place.info.id) % 6]
		fine.cyl(Vector3(0, -.2, 3.15), Vector3(0, 1.75, 3.15), .035, .03, Models.WOOD, 5)
		fine.cyl(Vector3(-.62, 1.28, 3.15), Vector3(.62, 1.32, 3.15), .028, .025, Models.WOOD, 5)
		fine.frustum(Vector3(0, .72, 3.15), Vector2(.52, .20), Vector2(.36, .16), .64, rag)
		for sx: float in [-1.0, 1.0]:
			fine.frustum(Vector3(sx * .40, 1.10, 3.15), Vector2(.36, .05), Vector2(.42, .12), .24, rag.darkened(.1))
			fine.tri_n(Vector3(sx * .60, 1.30, 3.13), Vector3(sx * .62, 1.24, 3.13), Vector3(sx * .82, 1.20, 3.13), Buildings.STRAW, Vector3.FORWARD)
		fine.blob(Vector3(0, 1.56, 3.15), Vector3(.14, .17, .14), Color(0.80, 0.68, 0.46), 7, 5, 0.04)
		fine.cyl(Vector3(0, 1.64, 3.15), Vector3(0, 1.66, 3.15), .27, .26, Buildings.STRAW, 9)
		fine.cyl(Vector3(0, 1.66, 3.15), Vector3(0, 1.82, 3.15), .15, .10, Buildings.STRAW.lightened(.06), 8)
		_sights.append(g)
		var pl: Array = []
		for r in 5:
			var at: Vector3 = xf * Vector3((r % 3 - 1) * 1.35, 0, -2.0 + (r * 2 % 5) * 1.0)
			at = world.ground(at.x, at.z)
			pl.append(_step(at, at + xf.basis * Vector3(.4, 0, -1), "hoe", 9.0, 16.0, "hoe"))
		pl.append(_step(pl[0].at, c, "idle", 4.0, 7.0, "hoe"))
		_add(seed0 + 1, "man", "work", pl)
		_add(seed0 + 4, "man", "work", [pl[3].duplicate(), pl[1].duplicate(), _step(_beside(g, 1.0, 3.9), g, "idle", 4.0, 8.0, "hoe"), pl[4].duplicate()])
	# Marktstand
	var mk := _spot(10.0, 26.0, 2.5)
	if mk != Vector3.INF:
		var yaw := place._face(mk)
		place._place(mk, yaw)
		k.box(Vector3(0, .72, 0), Vector3(2.3, .07, .85), Models.WOOD.lightened(0.12))
		for x: float in [-1.05, 1.05]:
			for z: float in [-.36, .36]:
				k.box(Vector3(x, 1.10, z), Vector3(.07, 2.2, .07), Models.WOOD)
		var stripe: Color = Folk.BRIGHT[int(place.info.id) % 8]
		for i in 7:
			var x0 := -1.35 + i * .386
			k.hexa([Vector3(x0, 2.02, -.95), Vector3(x0 + .386, 2.02, -.95), Vector3(x0 + .386, 2.34, .60), Vector3(x0, 2.34, .60), Vector3(x0, 2.06, -.95), Vector3(x0 + .386, 2.06, -.95), Vector3(x0 + .386, 2.38, .60), Vector3(x0, 2.38, .60)] as Array[Vector3], stripe if i % 2 == 0 else Models.CREAM)
			var c0 := (stripe if i % 2 == 0 else Models.CREAM).darkened(.05)
			fine.tri_n(Vector3(x0, 2.04, -.955), Vector3(x0 + .386, 2.04, -.955), Vector3(x0 + .193, 1.86, -.965), c0, Vector3.FORWARD)
			fine.tri_n(Vector3(x0, 2.04, -.955), Vector3(x0 + .386, 2.04, -.955), Vector3(x0 + .193, 1.86, -.965), c0.darkened(.2), Vector3.BACK)
		for i in 9:
			fine.box(Vector3(-1.0 + i * .25, .42, -.38), Vector3(.22, .52, .03), Models.WOOD.lightened(.06 + .05 * ((i * 3) % 4)))
		fine.box(Vector3(0, .30, .1), Vector3(2.1, .04, .6), Models.WOOD)
		Buildings.stamp(fine, "crate", Buildings.at(-.7, .32, .12, 0.0, 0.7))
		Buildings.stamp(fine, "sacks", Buildings.at(.4, .32, .12, 0.0, 0.6))
		Buildings.stamp(fine, "crate", Buildings.at(1.62, 0, -.1, 0.3))
		Buildings.stamp(fine, "basket", Buildings.at(1.62, .46, -.1, 0.0, 0.85))
		Buildings.stamp(fine, "basket", Buildings.at(-1.55, 0, -.25, 0.0, 1.1))
		# Bananenstaude und Tücher am Querholz
		fine.cyl(Vector3(-1.05, 2.0, -.36), Vector3(1.05, 2.0, -.36), .02, .02, Models.WOOD, 4)
		for i in 9:
			var a := i * 2.1
			fine.cyl(Vector3(-.55 + cos(a) * .05, 1.90 - .035 * i, -.36 + sin(a) * .05), Vector3(-.55 + cos(a) * .15, 1.97 - .035 * i, -.36 + sin(a) * .15), .028, .016, Color(0.93, 0.80, 0.26), 4)
		for i in 3:
			fine.box(Vector3(.28 + i * .28, 1.80, -.36), Vector3(.22, .38 + .06 * (i % 2), .03), Models.CLOTHS[(i * 2 + int(place.info.id)) % 6])
		for i in 4:
			var x := -.84 + i * .56
			k.cyl(Vector3(x, .75, 0), Vector3(x, .87, 0), .17, .25, Color(0.78, 0.60, 0.34), 10)
			for j in 8:
				k.blob(Vector3(x + cos(j * 2.4) * .13, .90 + .03 * (j % 3), sin(j * 2.4) * .13), Vector3.ONE * .062, [Color(0.93, 0.58, 0.16), Color(0.82, 0.22, 0.16), Color(0.94, 0.82, 0.30), Color(0.44, 0.62, 0.22)][i], 6, 4, 0.05)
		place._box_solid(Vector3(2.4, 1.0, .9), Vector3(0, .5, 0))
		var xf := place._k.xf
		_sights.append(mk)
		_add(seed0 + 3, "woman", "work", [_step(xf * Vector3(0, 0, .85), mk, "talk", 14.0, 30.0), _step(xf * Vector3(.6, 0, .85), mk, "idle", 6.0, 14.0)])
		var d2 := _doors[2 % _doors.size()]
		_add(seed0 + 7, "woman", "work", [_step(xf * Vector3(-.5, 0, -1.05), mk, "talk", 9.0, 16.0), _step(d2, d2 + (d2 - c), "stoop", 2.0, 4.0, "", "", "basket"), _step(_beside(d2, 1.0, 1.6), c, "idle", 5.0, 12.0)])
	# Wäscheleine
	var ln := _spot(16.0, 36.0, 2.4)
	if ln != Vector3.INF:
		place._place(ln, _rng.randf() * TAU)
		for x: float in [-1.9, 1.9]:
			k.cyl(Vector3(x, -.2, 0), Vector3(x, 1.95, 0), .045, .035, Models.WOOD, 6)
		k.cyl(Vector3(-1.9, 1.88, 0), Vector3(1.9, 1.88, 0), .008, .008, Models.CREAM, 4)
		for x: float in [-1.0, 1.0]:
			fine.cyl(Vector3(x * 1.9, 1.86, 0), Vector3(x * 2.5, .02, 0), .008, .008, Models.CREAM, 3)
			fine.cyl(Vector3(x * 1.72, 1.92, 0), Vector3(x * 2.08, 1.90, 0), .025, .022, Models.WOOD, 4)
		Buildings.stamp(fine, "basket", Buildings.at(1.45, 0, -.45, 0.0, 1.1))
		for i in 5:
			var lh := .60 + .16 * (i % 3)
			var lc: Color = Folk.BRIGHT[(i * 3 + int(place.info.id)) % 8]
			for q: float in [-.16, .16]:
				fine.box(Vector3(-1.35 + i * .62 + q, 1.885, 0), Vector3(.022, .07, .03), Models.WOOD.lightened(.3))
			fine.box(Vector3(-1.35 + i * .62, 1.88 - .02 * (i % 3) - lh + .10, 0), Vector3(.465, .05, .022), lc.lightened(.35) if i % 2 == 0 else lc.darkened(.3), Vector3(.05 * (i % 2), 0, 0))
			k.box(Vector3(-1.35 + i * .62, 1.88 - (.30 + .08 * (i % 3)), 0), Vector3(.46, .60 + .16 * (i % 3), .014), Folk.BRIGHT[(i * 3 + int(place.info.id)) % 8], Vector3(.05 * (i % 2), 0, 0))
		var xf := place._k.xf
		var pl: Array = []
		for i in 3:
			pl.append(_step(xf * Vector3(-1.2 + i * 1.1, 0, .48), xf * Vector3(-1.2 + i * 1.1, 0, 0), "hang", 6.0, 11.0))
			pl.append(_step(xf * Vector3(-1.2 + i * 1.1, 0, 1.0), xf * Vector3(-1.0 + i * 1.1, 0, 2.0), "stoop", 1.5, 2.5))
		_add(seed0 + 5, "woman", "work", pl)
	# Fegen vor der Hütte, Körbe flechten, Ziegen füttern
	var h := _doors[4 % _doors.size()]
	_add(seed0 + 6, "woman", "work", [_step(_beside(h, 0.4, 1.0), c, "sweep", 9.0, 15.0, "broom"), _step(_beside(h, 2.4, 1.6), h, "sweep", 9.0, 15.0, "broom"), _step(_beside(h, 4.6, 1.4), c, "idle", 4.0, 7.0, "broom")])
	var w := _doors[5 % _doors.size()]
	_add(seed0 + 1, "elder", "work", [_step(_beside(w, 1.2, 1.3), c, "weave", 200.0, 300.0, "weave")])
	if place.pen != Vector3.INF:
		_sights.append(place.pen)
		_add(seed0 + 2, "boy", "work", [_step(_beside(place.pen, 0.9, 5.7), place.pen, "feed", 7.0, 12.0, "hay"), _step(_beside(place.pen, 2.4, 5.8), place.pen, "idle", 5.0, 10.0, "stick"), _step(_beside(place.pen, 0.1, 6.4), c, "stoop", 2.0, 3.0)])
	# Plausch
	var tk := _spot(9.0, 26.0, 1.7)
	if tk != Vector3.INF:
		for i in 3:
			_add(seed0 + i * 2, ["man", "elder", "woman"][i], "work", [_step(_beside(tk, TAU * i / 3.0, .82), tk, "talk", 14.0, 30.0, "stick" if i == 1 else ""), _step(_beside(tk, TAU * i / 3.0, .82), tk, "laugh" if i == 0 else "idle", 3.0, 7.0, "stick" if i == 1 else "")])
	_kids(seed0)
	if _rng.randf() < 0.62:
		_tourists(seed0)


func _near_door(p: Vector3) -> Vector3:
	var best := _doors[0]
	for d in _doors:
		if WorldGen.flat_dist(d, p) < WorldGen.flat_dist(best, p):
			best = d
	return best


func _spot_out() -> Vector3:
	var p := _spot(38.0, 52.0, 1.0)
	return p if p != Vector3.INF else _doors[0]


func _kids(seed0: int) -> void:
	_pitch = _spot(17.0, 36.0, 6.0)
	if _pitch == Vector3.INF:
		_pitch = _spot(15.0, 42.0, 4.6)
	if _pitch != Vector3.INF:
		var a := _rng.randf() * TAU
		_pitch_x = Vector3(cos(a), 0, sin(a))
		_sights.append(_pitch)
		for sx: float in [-1.0, 1.0]:
			var gp := _pitch + _pitch_x * 5.2 * sx
			place._place(world.ground(gp.x, gp.z), atan2(-_pitch_x.x, -_pitch_x.z))
			for x: float in [-.9, .9]:
				place._k.cyl(Vector3(x, -.2, 0), Vector3(x, 1.25, 0), .035, .03, Models.WOOD, 6)
			place._k.cyl(Vector3(-.95, 1.22, 0), Vector3(.95, 1.22, 0), .028, .028, Models.WOOD.lightened(0.1), 6)
			for x: float in [-.9, .9]:
				place._n.ring(Vector3(x, 1.20, 0), Vector3(1, 1, 0).normalized(), .045, .012, Color(0.80, 0.70, 0.50), 6, 3)
		_ball.mesh = Folk.prop("ball")
		_ball.visibility_range_end = 130.0
		add_child(_ball)
		_bp = _pitch
		for i in 5:
			_add(seed0 + i, "boy" if i % 3 != 1 else "girl", "ball")
	_rope_at = _spot(9.0, 30.0, 2.5)
	if _rope_at != Vector3.INF:
		_sights.append(_rope_at)
		_rope.mesh = Folk.prop("rope")
		_rope.visibility_range_end = 90.0
		add_child(_rope)
		for i in 3:
			_add(seed0 + i + 2, "girl" if i != 1 else "boy", "rope")["seat"] = i
	if _rng.randf() < 0.6:
		_tag = _spot(12.0, 34.0, 4.0)
		if _tag != Vector3.INF:
			for i in 3:
				_add(seed0 + i + 1, "girl" if i == 1 else "boy", "tag")
	var hp := _add(seed0 + 4, "boy", "hoop")
	var hoop := MeshInstance3D.new()
	hoop.mesh = Folk.prop("hoop")
	hoop.visibility_range_end = 90.0
	add_child(hoop)
	hp["hoop"] = hoop


func _tourists(seed0: int) -> void:
	var v := _spot(17.0, 40.0, 4.2)
	if v == Vector3.INF:
		return
	place._place(v, place._face(v) + 0.7)
	_van(place._k)
	_van_fine(place._n)
	place._box_solid(Vector3(2.0, 2.1, 4.8), Vector3(0, 1.05, 0))
	_tour = v
	if _sights.is_empty():
		_sights.append(place.info.pos)
	_tour_i = _rng.randi() % _sights.size()
	_add(seed0, "guide", "tour")
	for i in _rng.randi_range(3, 5):
		_add(seed0 + i, "tourist", "tour")


## Safaribus mit Zebrastreifen und Klappdach
static func _van(k: MeshKit) -> void:
	var cream := Color(0.95, 0.92, 0.84)
	var dark := Color(0.16, 0.15, 0.15)
	k.bevel(Vector3(0, .80, 0), Vector3(1.90, .80, 4.60), .08, cream)
	k.frustum(Vector3(0, 1.18, .12), Vector2(1.84, 4.20), Vector2(1.62, 3.60), .72, Color(0.22, 0.32, 0.38))
	k.bevel(Vector3(0, 1.94, .14), Vector3(1.68, .10, 3.70), .03, cream)
	k.box(Vector3(0, 2.36, .20), Vector3(1.50, .06, 2.70), cream)
	for x: float in [-.68, .68]:
		for z: float in [-1.0, 0.2, 1.4]:
			k.cyl(Vector3(x, 1.96, z), Vector3(x, 2.35, z), .02, .02, dark, 5)
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.30, -.05, 1.15, 2.05]:
			k.box(Vector3(sx * .87, 1.52, z), Vector3(.09, .74, .09), cream, Vector3(0, 0, sx * .15))
		for i in 11:
			var z := -2.05 + i * .40
			k.box(Vector3(sx * .955, .84 + .05 * (i % 2), z), Vector3(.012, .62 - .10 * (i % 3), .13), dark, Vector3(.35 if i % 2 == 0 else -.2, 0, 0))
		for z: float in [-1.45, 1.45]:
			k.cyl(Vector3(sx * .74, .38, z), Vector3(sx * .97, .38, z), .38, .38, dark, 14)
			k.cyl(Vector3(sx * .95, .38, z), Vector3(sx * .985, .38, z), .20, .18, Models.STEEL, 10)
		k.cyl(Vector3(sx * .64, .88, -2.28), Vector3(sx * .64, .88, -2.34), .13, .12, Color(1, 0.96, 0.82), 12)
		k.box(Vector3(sx * .78, .88, 2.31), Vector3(.14, .28, .03), Color(0.80, 0.12, 0.08))
	k.box(Vector3(0, .50, -2.33), Vector3(1.86, .18, .14), dark)
	k.box(Vector3(0, .50, 2.33), Vector3(1.86, .18, .14), dark)


## Anbauten, die erst aus der Nähe auffallen
static func _van_fine(k: MeshKit) -> void:
	var dark := Color(0.16, 0.15, 0.15)
	var steel := Models.STEEL
	for sx: float in [-1.0, 1.0]:
		for z: float in [-1.45, 1.45]:
			k.cyl(Vector3(sx * .93, .40, z), Vector3(sx * .957, .40, z), .46, .46, Color(0.26, 0.24, 0.23), 12)
			k.cyl(Vector3(sx * .94, .38, z), Vector3(sx * .982, .38, z), .38, .35, dark.lightened(.06), 14)
			k.cyl(Vector3(sx * .97, .38, z), Vector3(sx * .998, .38, z), .19, .16, steel.lightened(.2), 9)
			k.cyl(Vector3(sx * .99, .38, z), Vector3(sx * 1.01, .38, z), .06, .05, dark, 6)
		k.box(Vector3(sx * 1.0, 1.30, -1.80), Vector3(.14, .20, .06), dark)
		k.box(Vector3(sx * .99, .46, 0), Vector3(.12, .05, 1.9), steel.darkened(.3))
		for z: float in [-1.02, .24]:
			k.box(Vector3(sx * .966, .92, z), Vector3(.02, .035, .15), steel)
		k.box(Vector3(sx * .60, .66, -2.32), Vector3(.22, .07, .03), Color(0.94, 0.58, 0.16))
	k.box(Vector3(0, .82, -2.32), Vector3(.74, .20, .03), dark)
	for i in 4:
		k.box(Vector3(0, .75 + i * .05, -2.34), Vector3(.72, .015, .015), steel.lightened(.2))
	k.box(Vector3(0, .50, -2.41), Vector3(.42, .11, .015), Models.CREAM)
	k.box(Vector3(0, .50, 2.41), Vector3(.42, .11, .015), Models.CREAM)
	Buildings.tyre(k, Vector3(.35, .98, 2.42), Vector3.BACK, .34, .18)
	k.cyl(Vector3(-.70, 1.95, 1.9), Vector3(-.78, 2.75, 2.1), .012, .006, dark, 3)
	# Ferngläser und Taschen auf dem Dach
	k.bevel(Vector3(-.3, 2.03, 1.72), Vector3(.62, .16, .34), .03, Color(0.50, 0.32, 0.20))
	k.bevel(Vector3(.36, 2.03, 1.72), Vector3(.44, .16, .32), .03, Color(0.28, 0.40, 0.36))


static func make_flames() -> Node3D:
	var n := Node3D.new()
	for i in 5:
		var k := MeshKit.new()
		var a := i * 1.3
		k.blob(Vector3(cos(a) * .10 * (i % 3), .30 + .06 * i, sin(a) * .10 * (i % 3)), Vector3(.15 - .015 * i, .34 - .03 * i, .15 - .015 * i), [Color(1.0, 0.42, 0.08), Color(1.0, 0.60, 0.14), Color(1.0, 0.80, 0.32)][i % 3], 7, 5, 0.12, i + 1)
		var m := k.instance()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
	return n


# Belegschaft der übrigen Orte

func _staff_garage() -> void:
	var s := int(place.info.id)
	var c: Vector3 = place.info.pos
	var y := place.yard_pos
	var a := _spot(12.0, 28.0, 2.0)
	if a != Vector3.INF:
		place._place(a, 0.0)
		var k := place._n
		place._k.box(Vector3(0, .82, 0), Vector3(1.2, .07, .6), Models.WOOD.lightened(.12))
		for x: float in [-.5, .5]:
			for z: float in [-.22, .22]:
				place._k.box(Vector3(x, .40, z), Vector3(.09, .82, .09), Models.WOOD)
		k.box(Vector3(0, .26, 0), Vector3(1.05, .04, .5), Models.WOOD)
		Buildings.stamp(k, "crate", Buildings.at(-.22, .28, 0, 0.0, 0.7))
		k.cyl(Vector3(.30, .28, 0), Vector3(.30, .52, 0), .11, .11, Color(0.24, 0.40, 0.46), 8)
		# Amboss
		k.frustum(Vector3(.2, .855, 0), Vector2(.28, .24), Vector2(.18, .16), .07, Models.STEEL.darkened(.25))
		k.box(Vector3(.2, .97, 0), Vector3(.40, .10, .17), Models.STEEL)
		k.cyl(Vector3(.40, .985, 0), Vector3(.60, 1.0, 0), .06, .015, Models.STEEL.lightened(.1), 6)
		k.box(Vector3(-.36, .875, .1), Vector3(.30, .025, .05), Models.STEEL, Vector3(0, .5, 0))
		k.box(Vector3(-.30, .875, -.12), Vector3(.24, .03, .03), Models.WOOD.lightened(.2), Vector3(0, -.3, 0))
		place._box_solid(Vector3(1.2, .9, .6), Vector3(0, .45, 0))
		_add(s, "mechanic", "work", [_step(a + Vector3(.1, 0, .62), a, "hammer", 10.0, 18.0, "hammer"), _step(_beside(a, 2.0, 1.6), c, "idle", 4.0, 8.0, "hammer")])
	_add(s + 1, "mechanic", "work", [_step(_beside(y, 1.0, 3.2), c, "stoop", 4.0, 7.0), _step(_doors[0], c, "idle", 4.0, 8.0, "", "can"), _step(_beside(y, 3.0, 4.0), c, "sweep", 8.0, 14.0, "broom")])
	_add(s + 2, "man", "work", [_step(_beside(y, 4.4, 3.4), _beside(y, 5.0, 4.6), "talk", 15.0, 30.0)])
	_add(s + 3, "elder", "work", [_step(_beside(y, 5.0, 4.6), _beside(y, 4.4, 3.4), "talk", 15.0, 30.0, "stick")])


func _staff_fuel() -> void:
	var s := int(place.info.id)
	var c: Vector3 = place.info.pos
	_add(s, "mechanic", "work", [_step(_beside(c, 1.0, 9.0), c, "sweep", 10.0, 18.0, "broom"), _step(_beside(c, 1.8, 10.0), c, "idle", 5.0, 9.0, "broom"), _step(_doors[0], c, "idle", 4.0, 8.0, "broom")])
	var p := _spot(9.0, 18.0, 1.6)
	if p != Vector3.INF:
		_add(s + 1, "man", "work", [_step(_beside(p, 0.0, .8), p, "talk", 14.0, 30.0)])
		_add(s + 2, "woman", "work", [_step(_beside(p, PI, .8), p, "talk", 14.0, 30.0), _step(_beside(p, PI, .8), p, "laugh", 3.0, 5.0)])


func _staff_clinic() -> void:
	var s := int(place.info.id)
	var c: Vector3 = place.info.pos
	var d := _doors[0]
	_add(s, "doctor", "work", [_step(_beside(d, 1.0, 1.5), c, "idle", 5.0, 10.0), _step(_beside(place.yard_pos, 2.0, 3.6), d, "talk", 8.0, 14.0), _step(d, d + (d - c), "idle", 4.0, 8.0)])
	var b := _spot(12.0, 26.0, 2.2)
	if b != Vector3.INF:
		for i in 3:
			_add(s + i * 3, ["woman", "elder", "boy"][i], "work", [_step(_beside(b, 1.0 + i * 1.1, 1.3), c, "sit", 200.0, 300.0)])
		_add(s + 1, "doctor", "work", [_step(_beside(b, 1.4, 2.3), b, "talk", 10.0, 18.0), _step(d, c, "idle", 4.0, 9.0), _step(_beside(b, 2.7, 2.3), b, "stoop", 4.0, 7.0)])


func _staff_ranger() -> void:
	var s := int(place.info.id)
	var c: Vector3 = place.info.pos
	var out := _spot(16.0, 32.0, 1.6)
	if out != Vector3.INF:
		_add(s, "ranger", "work", [_step(out, out + (out - c) * 4.0, "spy", 14.0, 26.0, "binocular"), _step(_beside(out, 2.0, 1.4), c, "idle", 4.0, 8.0, "binocular")])
	_add(s + 1, "ranger", "work", [_step(_doors[0], c, "idle", 5.0, 9.0), _step(_beside(c, 0.5, 16.0), c, "idle", 5.0, 8.0), _step(_beside(c, 2.6, 17.0), c, "point", 4.0, 7.0)])
	_sights.append(_beside(c, 0.2, 24.0))
	_sights.append(_doors[0])
	_sights.append(_beside(c, 3.4, 22.0))
	_tourists(s)


# --- Ablauf -------------------------------------------------------------------

func _phase() -> int:
	var h := Game.clock
	if feast > 0.0 and _fire != Vector3.INF:
		return EVENING
	if h < DAWN or h >= NIGHT:
		return SLEEP
	return EVENING if h >= DUSK and _fire != Vector3.INF else DAY


## Alle gleich an ihren Platz stellen (beim Laden und wenn man von weit her kommt)
func _settle() -> void:
	_part = _phase()
	_seats()
	for p in folk:
		p.greet = 0.0
		p.v = 0.0
		p["in"] = _part == SLEEP and p.seat < 0
		var at := _target(p)
		at += place.push(at, 0.35)
		p.pos = world.ground(at.x, at.z)
		(p.f as Figure).visible = not p["in"]
		_put(p)
	_bp = _pitch if _pitch != Vector3.INF else Vector3.ZERO
	_bv = Vector3.ZERO


## Plätze rund ums Feuer verteilen
func _seats() -> void:
	var n := 0
	for p in folk:
		p.seat = -1
		if _part == EVENING and n < 18 and p.job != "hoop":
			p.seat = n
			n += 1
		elif _part == SLEEP:
			p.seat = -1
		elif p.job == "rope" and _part == DAY:
			p.seat = _rope_seat(p)


func _rope_seat(p: Dictionary) -> int:
	var i := 0
	for q in folk:
		if q == p:
			return i
		if q.job == "rope":
			i += 1
	return 0


func _fire_seat(p: Dictionary) -> Vector3:
	var i: int = p.seat
	# Vier tanzen innen, die anderen sitzen im Kreis
	if i % 5 == 4:
		# Alle Viertelminute geht jeder zu Fuß einen Platz weiter
		var a := floorf(_t / 15.0 + i * 0.07) * TAU / 6.0 + (i / 5) * TAU / 3.0
		return _beside(_fire, a, 1.75)
	return _beside(_fire, TAU * i / 18.0 + 0.1, 2.85 + 0.55 * (i % 2))


func _target(p: Dictionary) -> Vector3:
	if _part == SLEEP:
		return p.home
	if _part == EVENING:
		return _fire_seat(p) if p.seat >= 0 else p.home
	match p.job:
		"ball":
			return _pitch + _pitch_x.rotated(Vector3.UP, int(p.n) * 1.26) * 2.6
		"tag":
			return _beside(_tag, int(p.n) * 2.1, 2.0)
		"rope":
			return _rope_spot(p.seat)
		"tour":
			return _tour_spot(p)
		"hoop":
			return p.at if p.at != Vector3.INF else p.home
	if (p.plan as Array).is_empty():
		return p.home
	return p.plan[p.i].at


func _rope_spot(i: int) -> Vector3:
	return _beside(_rope_at, [0.0, PI, 0.0][clampi(i, 0, 2)], [1.65, 1.65, 0.0][clampi(i, 0, 2)])


func _tour_spot(p: Dictionary) -> Vector3:
	var s := _sights[_tour_i % _sights.size()]
	var c: Vector3 = place.info.pos
	var a := atan2(c.z - s.z, c.x - s.x) + 0.25
	var i: int = int(p.n) % 6
	if (p.f as Figure).sp.role == "guide":
		a -= 0.75
	var q := _beside(s, a, 5.6) if (p.f as Figure).sp.role == "guide" else _beside(s, a + (i - 2.0) * 0.17, 6.9 + 0.7 * (i % 2))
	return q + place.push(q, 0.35)


func _put(p: Dictionary, dt := 0.0) -> void:
	var f: Figure = p.f
	var s := f.scale
	# Auch wer schlagartig woanders hinwill, dreht sich dorthin
	p["show"] = rotate_toward(p.get("show", p.yaw), p.yaw, dt * 11.0) if dt > 0.0 else p.yaw
	f.transform = Transform3D(Basis(Vector3.UP, p.show), p.pos)
	f.scale = s


func _process(dt: float) -> void:
	var tr := Game.truck
	if tr == null or not is_instance_valid(tr) or folk.is_empty():
		return
	dt = minf(dt, 0.1)
	var tp := tr.global_position
	var near := WorldGen.flat_dist(tp, place.info.pos) < REACH
	if not near:
		awake = false
		if _crackle != null and _crackle.playing:
			_crackle.stop()
		return
	if not awake:
		awake = true
		_settle()
	_t += dt
	_pound += dt * 5.2
	feast = maxf(feast - dt, 0.0)
	var now := _phase()
	if now != _part:
		_part = now
		_seats()
		for p in folk:
			p.t = _rng.randf() * 6.0      # nicht alle im selben Augenblick
			p["wake"] = _rng.randf() * 25.0
	_ambience(dt)
	if _part == DAY:
		_play(dt, tr)
	_pound_at = Vector3.INF
	for p in folk:
		_live(p, dt, tr)
	_noises(dt)


## Stampfen, Trommeln und das Knistern des Feuers
func _noises(dt: float) -> void:
	var hit := floori((_pound - PI * 0.5) / PI)
	if _pound_at != Vector3.INF and hit != floori((_pound - dt * 5.2 - PI * 0.5) / PI):
		Game.sfx_at("pound", _pound_at, -5.0, 55.0)
	if _part == EVENING:
		var b := int(_t / 0.2856)
		if b != _beat:
			_beat = b
			var n: String = ["drum", "", "drum_hi", "drum_hi", "drum", "", "drum_hi", ""][b % 8]
			if n != "":
				Game.sfx_at(n, _fire + Vector3(0, 0.6, 0), -5.0 + _rng.randf_range(-1.5, 1.0), 120.0)
	var burn := _flames != null and _flames.visible
	if burn and _crackle == null:
		_crackle = AudioKit.attach("fire", _flames, -6.0, 40.0)
	if _crackle != null:
		_crackle.volume_db = -6.0 + linear_to_db(maxf(AudioKit.it.level if AudioKit.it != null else 0.0, 0.001))
		if _crackle.playing != burn:
			_crackle.playing = burn


func _ambience(dt: float) -> void:
	var dark := _part != DAY
	if _flames != null:
		_flames.visible = dark
		if dark:
			var i := 0
			for m in _flames.get_children():
				(m as Node3D).scale = Vector3(1.0, 0.85 + sin(_t * (7.0 + i) + i * 2.0) * 0.28, 1.0)
				i += 1
		var e := (2.6 + sin(_t * 11.0) * 0.25 + sin(_t * 17.3) * 0.18) if dark else 0.0
		_light.light_energy = move_toward(_light.light_energy, e * (0.45 if _part == SLEEP else 1.0), dt * 6.0)
	for s in _smoke:
		s.emitting = not (_part == SLEEP)
	_flash.light_energy = move_toward(_flash.light_energy, 0.0, dt * 40.0)
	_rope.visible = _part == DAY and _rope_at != Vector3.INF
	_ball.visible = _pitch != Vector3.INF


## Ball, Seil, Fangen und Reisegruppe
func _play(dt: float, tr: Truck) -> void:
	if _pitch != Vector3.INF:
		_ball_step(dt, tr)
	if _rope_at != Vector3.INF:
		_rope_ph = fposmod(_rope_ph + dt * TAU * 1.05, TAU)
		# Die Enden kreisen mit den Händen der beiden, die schwingen
		_rope.transform = Transform3D(Basis(Vector3.RIGHT, _rope_ph).scaled_local(Vector3(1.32, 0.585, 0.585)), _rope_at + _rope_end(0.0))
		var ready := 0
		for p in folk:
			if p.job == "rope" and p.greet <= 0.0 and WorldGen.flat_dist(p.pos, _rope_spot(p.seat)) < 0.35 and p.v == 0.0 and (int(p.seat) == 2 or _facing(p, _rope_at)):
				ready += 1
		_rope.visible = ready == 3
	_tag_wait = maxf(_tag_wait - dt, 0.0)
	if _tour != Vector3.INF:
		_tour_t -= dt
		if _tour_t <= 0.0:
			_tour_t = _rng.randf_range(26.0, 42.0)
			_tour_i = (_tour_i + 1 + _rng.randi() % 2) % _sights.size()


func _ball_step(dt: float, tr: Truck) -> void:
	_joy = maxf(_joy - dt, 0.0)
	_bv.y -= 9.8 * dt
	_bp += _bv * dt
	var g := world.height_at(_bp.x, _bp.z) + 0.13
	if _bp.y < g:
		_bp.y = g
		_bv.y = absf(_bv.y) * 0.45 if absf(_bv.y) > 0.8 else 0.0
		var roll := Vector3(_bv.x, 0, _bv.z)
		roll = roll.move_toward(Vector3.ZERO, dt * 1.7)
		_bv = Vector3(roll.x, _bv.y, roll.z)
	# Der Wagen schiebt den Ball weg
	var d := _bp - tr.global_position
	d.y = 0.0
	if d.length() < 2.6:
		_bv += d.normalized() * maxf(tr.linear_velocity.length(), 1.5) * dt * 12.0
	var out := place.push(_bp, 0.15)
	if out != Vector3.ZERO:
		_bp += out
		_bv = _bv.bounce(out.normalized()) * 0.5
	var rel := _bp - _pitch
	rel.y = 0.0
	var x := rel.dot(_pitch_x)
	var z := rel.dot(Vector3(-_pitch_x.z, 0, _pitch_x.x))
	if _joy <= 0.0 and absf(x) > 5.2 and absf(x) < 6.4 and absf(z) < 0.95 and _bp.y < g + 1.1:
		_joy = 2.8
		goals += 1
		_bv *= 0.2
	elif rel.length() > 6.6 and _joy <= 0.0:
		# Einwurf: der Ball kommt zurück ins Feld
		_bv = -rel.normalized() * 3.0 + Vector3(0, 2.0, 0)
	if _joy > 0.0 and _joy < 0.2:
		_bp = _pitch + Vector3(0, 0.6, 0)
		_bv = Vector3.ZERO
	var ax := Vector3(_bv.z, 0, -_bv.x)
	if ax.length() > 0.05:
		_ball.basis = Basis(ax.normalized(), ax.length() * dt / 0.13) * _ball.basis.orthonormalized()
	_ball.position = _bp


## Schritt eines Menschen: ausweichen, begrüßen, dann das, was gerade dran ist.
func _live(p: Dictionary, dt: float, tr: Truck) -> void:
	var f: Figure = p.f
	if p["in"]:
		# Einer nach dem anderen tritt vor die Tür
		p["wake"] = float(p.get("wake", 0.0)) - dt
		if _part == SLEEP or p["wake"] > 0.0:
			return
		p["in"] = false
		f.visible = true
	var pos: Vector3 = p.pos
	var tp := tr.global_position
	var vel := tr.linear_velocity
	vel.y = 0.0
	var tv := vel.length()
	var rel := pos - tp
	rel.y = 0.0
	var d := rel.length()
	var focus := Vector3.INF
	if d < 18.0:
		focus = tp + Vector3(0, 0.7, 0)
	f.jump = 0.0
	p.cool = maxf(float(p.cool) - dt, 0.0)
	p.wave = maxf(float(p.wave) - dt, 0.0)
	# Aus dem Weg! Wer hupt, bekommt auch im Stand und beim Anrollen Platz.
	var flee := Vector3.ZERO
	if tr.horn and tv < 4.0 and tr.forward_speed() > -0.5:
		vel = -tr.global_basis.z * 4.0
		vel.y = 0.0
		tv = maxf(vel.length(), 1.0)
	if tv > 0.8:
		var fw := vel / tv
		var ahead := rel.dot(fw)
		var side := rel - fw * ahead
		if ahead > -2.6 and ahead < 4.5 + tv * 1.5 and side.length() < 2.7:
			flee = side.normalized() if side.length() > 0.15 else Vector3(-fw.z, 0, fw.x) * float(p.side)
			if ahead < 3.4 and side.length() < 1.7:
				pos += flee * dt * (3.0 + tv)
	elif d < 2.4:
		flee = rel.normalized() if d > 0.1 else Vector3.RIGHT
	if tr.trailer != null:
		var q := pos - tr.trailer.global_position
		q.y = 0.0
		if q.length() < 2.3:
			flee = q.normalized()
			pos += flee * dt * (2.0 + tv)
	if flee != Vector3.ZERO:
		p.pos = pos
		f.act = "idle"
		p.erase("path")
		_go(p, pos + flee * 3.0, 4.6, dt, true)
		_put(p, dt)
		f.tick(dt, p.v, focus)
		return
	# Kinder rennen herbei und winken, wenn jemand langsam ins Dorf fährt
	if p.kid and _part == DAY and p.cool <= 0.0 and p.greet <= 0.0 and p.job != "work" and d < 30.0 and d > 5.0 and tr.speed_kmh() < 24.0:
		p.greet = 9.0 + _rng.randf() * 4.0
		p.off = Vector3(4.2 + _rng.randf() * 1.6, 0, _rng.randf_range(-2.8, 2.8))
	if p.greet > 0.0:
		p.greet = float(p.greet) - dt
		if p.greet <= 0.0 or d > 36.0:
			p.greet = 0.0
			p.cool = _rng.randf_range(50.0, 90.0)
		var o: Vector3 = p.off
		if tr.global_basis.x.dot(rel) < 0.0:
			o.x = -o.x
		var at := tp + tr.global_basis.x * o.x + tr.global_basis.z * o.z
		f.hold("", "")
		var there := WorldGen.flat_dist(at, pos) < 0.7
		f.act = "cheer" if there and int(p.n) % 3 == 0 else "wave"
		if there:
			p.v = 0.0
			_turn(p, tp, dt)
			f.jump = absf(sin(_t * 6.5 + int(p.n))) * 0.16 if int(p.n) % 3 == 0 else 0.0
		else:
			_go(p, at, 3.6, dt)
		_put(p, dt)
		f.tick(dt, p.v, focus)
		return
	if _part != DAY:
		_rest(p, dt, focus)
	else:
		match p.job:
			"ball":
				_kick_about(p, dt)
				focus = _bp if d > 9.0 else focus
			"tag":
				_catch(p, dt)
			"rope":
				_skip(p, dt)
			"hoop":
				_hoop(p, dt)
			"tour":
				focus = _sightsee(p, dt, tr, focus)
			_:
				_work(p, dt, d, focus)
				if focus != Vector3.INF and f.act in ["pound", "hoe", "stir", "draw", "hammer", "weave", "hang"] and d > 9.0:
					focus = Vector3.INF
	_put(p, dt)
	f.tick(dt, p.v, focus)


func _turn(p: Dictionary, to: Vector3, dt: float) -> void:
	var d := to - (p.pos as Vector3)
	if absf(d.x) + absf(d.z) > 0.05:
		p.yaw = rotate_toward(p.yaw, atan2(-d.x, -d.z), dt * 3.6)


## Schon hingedreht? Erst dann hinsetzen oder mit der Arbeit anfangen
func _facing(p: Dictionary, to: Vector3) -> bool:
	var d := to - (p.pos as Vector3)
	return absf(d.x) + absf(d.z) <= 0.05 or absf(angle_difference(p.yaw, atan2(-d.x, -d.z))) < 0.15


## Begehbare Felder des Ortes; gesperrt ist nur, was an Gebäude grenzt.
func _make_grid() -> void:
	var c: Vector3 = place.info.pos
	_grid.region = Rect2i(-HALF, -HALF, HALF * 2, HALF * 2)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(c.x, c.z)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for b in place._blocks:
		var m := _cell(b.p)
		var r := ceili((float(b.r) + 0.5) / CELL)
		for x in range(m.x - r, m.x + r + 1):
			for y in range(m.y - r, m.y + r + 1):
				var id := Vector2i(x, y)
				if _grid.is_in_boundsv(id):
					var q := _grid.get_point_position(id)
					if place.push(Vector3(q.x, c.y, q.y), 0.42) != Vector3.ZERO:
						_grid.set_point_solid(id)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi((p.x - _grid.offset.x) / CELL), roundi((p.z - _grid.offset.y) / CELL))


## Nächstes freies Feld; wer an einer Wand steht, steht selbst auf einem gesperrten
func _free_cell(p: Vector3) -> Vector2i:
	var m := _cell(p)
	if not _grid.is_in_boundsv(m):
		return NOWHERE
	if not _grid.is_point_solid(m):
		return m
	var best := NOWHERE
	var bd := INF
	for x in range(-4, 5):
		for y in range(-4, 5):
			var id := m + Vector2i(x, y)
			if _grid.is_in_boundsv(id) and not _grid.is_point_solid(id):
				var d := _grid.get_point_position(id).distance_squared_to(Vector2(p.x, p.z))
				if d < bd:
					bd = d
					best = id
	return best


func _open(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.3)
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		var id := _cell(Vector3(q.x, 0, q.y))
		if not _grid.is_in_boundsv(id) or _grid.is_point_solid(id):
			return false
	return true


## Nächster Punkt auf dem Weg nach `to`
func _way(p: Dictionary, to: Vector3, dt: float) -> Vector3:
	var pos: Vector3 = p.pos
	p["mt"] = float(p.get("mt", 0.0)) + dt
	var again := WorldGen.flat_dist(p.get("goal", Vector3.INF), to) > 1.5 or not p.has("path")
	if p.mt > 2.0:
		# Kein Fortschritt oder abgedrängt: neu planen
		again = again or WorldGen.flat_dist(pos, p.get("mark", Vector3.INF)) < 0.35
		p["mt"] = 0.0
		p["mark"] = pos
	if again:
		p["goal"] = to
		var out := PackedVector2Array()
		var a := _free_cell(pos)
		var b := _free_cell(to)
		if a != NOWHERE and b != NOWHERE:
			var raw := _grid.get_point_path(a, b, true)
			# Gerade Stücke zusammenfassen
			var i := 0
			if a != _cell(pos) and raw.size() > 0:
				out.append(raw[0])
			while i < raw.size():
				var k := mini(i + 1, raw.size() - 1)
				var j := raw.size() - 1
				while j > k and not _open(raw[i], raw[j]):
					j -= maxi((j - k) / 6, 1)
				if j <= i:
					break
				out.append(raw[j])
				i = j
			if out.size() > 0 and b == _cell(to):
				out.remove_at(out.size() - 1)       # das letzte Stück geht direkt zum Ziel
		p["path"] = out
	var path: PackedVector2Array = p.path
	while path.size() > 0 and Vector2(pos.x, pos.z).distance_to(path[0]) < 0.45:
		path.remove_at(0)
		p["path"] = path
	return to if path.is_empty() else Vector3(path[0].x, pos.y, path[0].y)


## Zu einem Punkt laufen, um Gebäude herum. true = angekommen
func _go(p: Dictionary, to: Vector3, speed: float, dt: float, direct := false) -> bool:
	var pos: Vector3 = p.pos
	var d := to - pos
	d.y = 0.0
	var l := d.length()
	if l < 0.12:
		p.v = 0.0
		p.stuck = 0.0
		return true
	if not direct and p.v == 0.0 and (p.f as Figure).low():
		return false                             # erst aufstehen
	var dir := d / l
	if not direct and l > 1.0 and (p.job not in ["ball", "tag"] or p.greet > 0.0 or _part != DAY):
		var w := _way(p, to, dt) - pos
		w.y = 0.0
		if w.length() > 0.02:
			dir = w.normalized()
	elif l > 1.2:
		var n := place.nearest(pos, 1.3)
		if n != Vector3.ZERO and n.dot(dir) < 0.0:
			var tan := Vector3(-n.z, 0, n.x).normalized()
			var side := tan.dot(dir)
			if absf(side) > 0.25:
				p.side = signf(side)
			dir = (dir + tan * float(p.side) * 1.6 + n.normalized() * 0.35).normalized()
	if not direct and p.v == 0.0 and absf(angle_difference(p.yaw, atan2(-dir.x, -dir.z))) > 0.5:
		# Aus dem Stand erst umdrehen, dann losgehen
		p.yaw = rotate_toward(p.yaw, atan2(-dir.x, -dir.z), dt * (4.0 if speed < 2.0 else 6.5))
		p.stuck = float(p.stuck) + dt
		return false
	if not direct:
		# In die Kurve langsamer, beim Umdrehen fast stehen
		speed *= clampf(0.65 + 0.55 * cos(angle_difference(p.yaw, atan2(-dir.x, -dir.z))), 0.2, 1.0)
	p.v = move_toward(p.v, minf(speed, maxf(l * 2.5, 0.35)), dt * 6.0)
	p.yaw = rotate_toward(p.yaw, atan2(-dir.x, -dir.z), dt * (6.5 if speed < 2.0 else 9.0))
	pos += dir * minf(float(p.v) * dt, l)
	pos += place.push(pos, 0.28)
	p.stuck = float(p.stuck) + dt
	p.pos = world.ground(pos.x, pos.z)
	return false


func _work(p: Dictionary, dt: float, d: float, _focus: Vector3) -> void:
	var f: Figure = p.f
	var plan: Array = p.plan
	if plan.is_empty():
		return
	var s: Dictionary = plan[p.i]
	if WorldGen.flat_dist(p.pos, s.at) > (0.12 if p.v > 0.0 else 0.4) and p.stuck < 70.0:
		f.act = "idle"
		f.hold(s.wh if s.wh != "" else (s.hand if s.hand not in ["weave"] else ""), s.wo)
		_go(p, s.at, 1.25 if not p.kid else 1.6, dt)
		p.t = _rng.randf_range(s.d0, s.d1)
		return
	p.v = 0.0
	p.stuck = 0.0
	_turn(p, s.face, dt)
	f.hold(s.hand, s.head)
	f.act = s.act if f.act == s.act or _facing(p, s.face) else "idle"
	if s.act == "pound":
		_pound_at = p.pos
		f.phase = _pound + (PI if int(p.n) % 2 == 0 else 0.0)
	elif s.act in ["idle", "talk", "sit"] and d < 20.0 and d > 3.0:
		# Kurz grüßen, dann weitermachen
		if p.cool <= 0.0:
			p.wave = 3.2
			p.cool = _rng.randf_range(20.0, 40.0)
		if p.wave > 0.0 and s.act != "sit":
			f.act = "wave"
	p.t = float(p.t) - dt
	if p.t <= 0.0:
		p.i = (int(p.i) + 1) % plan.size()
		p.t = _rng.randf_range(plan[p.i].d0, plan[p.i].d1)


func _kick_about(p: Dictionary, dt: float) -> void:
	var f: Figure = p.f
	f.hold()
	if _joy > 0.0:
		p.v = 0.0
		f.act = "cheer"
		f.jump = absf(sin(_t * 6.0 + int(p.n) * 1.7)) * 0.30
		return
	p.kick = maxf(float(p.kick) - dt, 0.0)
	f.act = "kick" if p.kick > 0.25 else "idle"
	if p.kick > 0.25:
		p.v = 0.0
		return
	# Der Nächste läuft zum Ball, die anderen bieten sich an
	var best: Dictionary = {}
	var bd := INF
	for q in folk:
		if q.job == "ball" and q.greet <= 0.0:
			var e := WorldGen.flat_dist(q.pos, _bp) + (2.5 if q.kick > 0.0 else 0.0)
			if e < bd:
				bd = e
				best = q
	var pos: Vector3 = p.pos
	if best == p:
		var goal := _pitch + _pitch_x * (5.6 if int(p.n) % 2 == 0 else -5.6)
		if WorldGen.flat_dist(pos, _bp) < 0.55 and _bp.y < pos.y + 0.7:
			if not p.has("aim"):
				var aim := goal
				if _rng.randf() < 0.6:
					for q in folk:
						if q.job == "ball" and q != p and int(q.n) % 2 == int(p.n) % 2:
							aim = q.pos
				var k := aim - _bp
				k.y = 0.0
				p["aim"] = k.normalized().rotated(Vector3.UP, _rng.randf_range(-0.38, 0.38))
			var to: Vector3 = p.aim
			if absf(angle_difference(p.yaw, atan2(-to.x, -to.z))) > 0.6:
				# Ball stoppen und erst in Schussrichtung drehen
				_bv = Vector3.ZERO
				p.v = 0.0
				p.yaw = rotate_toward(p.yaw, atan2(-to.x, -to.z), dt * 6.5)
				return
			p.erase("aim")
			_bv = to * _rng.randf_range(4.2, 6.8) + Vector3(0, _rng.randf_range(0.6, 2.2), 0)
			p.yaw = atan2(-to.x, -to.z)
			p.kick = 0.9
			return
		_go(p, _bp + _bv * 0.25, 3.5, dt)
	else:
		var w := _pitch + (_bp - _pitch) * 0.45 + _pitch_x.rotated(Vector3.UP, int(p.n) * 1.26 + sin(_t * 0.4 + int(p.n))) * 2.7
		if WorldGen.flat_dist(pos, w) > (0.9 if p.v < 0.1 else 0.3):
			_go(p, w, 2.5, dt)
		else:
			p.v = 0.0
			_turn(p, _bp, dt)


func _catch(p: Dictionary, dt: float) -> void:
	var f: Figure = p.f
	f.hold()
	f.act = "idle"
	var team: Array[Dictionary] = []
	for q in folk:
		if q.job == "tag":
			team.append(q)
	var it := team[_it % team.size()]
	var pos: Vector3 = p.pos
	if it == p:
		if _tag_wait > 0.0:
			p.v = 0.0
			f.act = "laugh"
			return
		var prey: Dictionary = {}
		var bd := INF
		for q in team:
			if q != p and WorldGen.flat_dist(q.pos, pos) < bd:
				bd = WorldGen.flat_dist(q.pos, pos)
				prey = q
		if bd < 0.75:
			_it = team.find(prey)
			_tag_wait = 1.8
			return
		_go(p, prey.pos, 3.7, dt)
		return
	# Haken schlagen und im Kreis bleiben
	var away := pos - (it.pos as Vector3)
	away.y = 0.0
	var home := _tag - pos
	home.y = 0.0
	if away.length() > 4.2 and _tag_wait <= 0.0 or _tag_wait > 0.9:
		p.v = 0.0
		f.act = "cheer" if int(_t * 0.5 + int(p.n)) % 3 == 0 else "idle"
		_turn(p, it.pos, dt)
		return
	var dir := away.normalized() + home * 0.16 * clampf(home.length() - 1.5, 0.0, 6.0) + Vector3(-away.z, 0, away.x).normalized() * sin(_t * 1.7 + int(p.n) * 2.0) * 0.9
	_go(p, pos + dir.normalized() * 2.5, 3.4, dt)


func _rope_end(x: float) -> Vector3:
	return Vector3(x, 0.70, 0) + Basis(Vector3.RIGHT, _rope_ph) * Vector3(0, -0.085, 0)


func _skip(p: Dictionary, dt: float) -> void:
	var f: Figure = p.f
	f.hold()
	var at := _rope_spot(p.seat)
	f.act = "idle"
	if WorldGen.flat_dist(p.pos, at) > (0.15 if p.v > 0.0 else 0.35):
		_go(p, at, 2.6, dt)
		return
	p.v = 0.0
	if int(p.seat) < 2:
		_turn(p, _rope_at, dt)
		if _rope.visible:
			f.act = "turn_rope"
			f.phase = _rope_ph + PI * 0.5
			f.rig = {"rope": _rope_at + _rope_end(1.32 if p.pos.x > _rope_at.x else -1.32)}
	else:
		_turn(p, _rope_at + Vector3(0, 0, -3), dt)
		if _rope.visible:
			f.act = "skip"
			# In der Luft, während das Seil unten durchläuft
			var x := wrapf(_rope_ph, -PI, PI) / 1.35
			f.jump = maxf(1.0 - x * x, 0.0) * 0.44
		p.t = float(p.t) - dt
		if p.t <= 0.0:
			# Platztausch: der Nächste darf springen
			p.t = _rng.randf_range(12.0, 22.0)
			var a := _rng.randi() % 2
			for q in folk:
				if q.job == "rope" and q != p and int(q.seat) == a:
					q.seat = 2
					q.t = _rng.randf_range(12.0, 22.0)
			p.seat = a


func _hoop(p: Dictionary, dt: float) -> void:
	var f: Figure = p.f
	f.act = "idle"
	f.hold("stick")
	var hoop: Node3D = p.hoop
	hoop.visible = true
	if p.at == Vector3.INF or WorldGen.flat_dist(p.pos, p.at) < 1.5 or p.stuck > 25.0:
		p.stuck = 0.0
		var c: Vector3 = place.info.pos
		var rel: Vector3 = (p.pos as Vector3) - c
		var a := atan2(rel.z, rel.x) + _rng.randf_range(0.5, 1.1)
		p.at = _beside(c, a, _rng.randf_range(12.0, 20.0))
		if p.t <= 0.0:
			p.t = _rng.randf_range(20.0, 40.0)
	p.t = float(p.t) - dt
	if p.t < 5.0:
		p.v = move_toward(p.v, 0.0, dt * 5.0)
		if p.t <= 0.0:
			p.t = _rng.randf_range(20.0, 40.0)
	else:
		_go(p, p.at, 2.7, dt)
	var fw := Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var g: Vector3 = (p.pos as Vector3) + fw * 0.85
	g.y = world.height_at(g.x, g.z) + 0.32
	p["roll"] = fposmod(float(p.get("roll", 0.0)) - float(p.v) * dt / 0.32, TAU)
	hoop.transform = Transform3D(Basis(Vector3.UP, p.yaw) * Basis(Vector3.BACK, 0.06) * Basis(Vector3.RIGHT, p.roll), g)


func _sightsee(p: Dictionary, dt: float, tr: Truck, focus: Vector3) -> Vector3:
	var f: Figure = p.f
	var guide: bool = f.sp.role == "guide"
	var s := _sights[_tour_i % _sights.size()] + Vector3(0, 0.8, 0)
	f.hold("" if guide or int(p.n) % 4 == 3 else "camera")
	# Ein fremder Geländewagen ist natürlich auch ein Foto wert
	var car := WorldGen.flat_dist(tr.global_position, p.pos) < 17.0 and tr.speed_kmh() < 25.0
	if not car and WorldGen.flat_dist(p.pos, _tour_spot(p)) > (0.2 if p.v > 0.0 else 0.6):
		f.act = "idle"
		_go(p, _tour_spot(p), 1.15 + 0.08 * (int(p.n) % 3), dt)
		return focus
	p.v = 0.0
	p.stuck = 0.0
	var look := tr.global_position + Vector3(0, 0.6, 0) if car else s
	p.t = float(p.t) - dt
	if p.t <= 0.0:
		p.t = _rng.randf_range(3.0, 7.0)
		var acts: Array = ["point", "talk", "talk", "idle"] if guide else (["photo", "photo", "kneel_photo", "look_out", "talk"] if f.hand == "camera" else ["selfie", "scroll", "look_out", "idle", "laugh"])
		p.act = acts[_rng.randi() % acts.size()]
	if p.act == "selfie":
		_turn(p, (p.pos as Vector3) * 2.0 - look, dt)
		f.hold("phone")
		f.act = "selfie"
		return Vector3.INF
	_turn(p, look, dt)
	f.act = p.act
	if p.act in ["look_out", "scroll"]:
		f.hold("phone" if p.act == "scroll" else "")
	if p.act in ["photo", "kneel_photo"] and _rng.randf() < dt * 0.35:
		_flash.position = (p.pos as Vector3) + Vector3(0, 1.5, 0) + (look - (p.pos as Vector3)).normalized() * 0.4
		_flash.light_energy = 3.5
	return look


## Abend am Feuer, danach in die Hütte
func _rest(p: Dictionary, dt: float, focus: Vector3) -> void:
	var f: Figure = p.f
	if p.has("hoop"):
		(p.hoop as Node3D).visible = false
	f.hold()
	f.act = "idle"
	if p.t > 0.0:
		p.t = float(p.t) - dt
		p.v = 0.0
		return
	var at := _target(p)
	if _part == SLEEP or p.seat < 0:
		if _go(p, at, 1.4, dt) or p.stuck > 60.0:
			p["in"] = true
			p.stuck = 0.0
			f.visible = false
		return
	var i: int = p.seat
	var dancer := i % 5 == 4
	if WorldGen.flat_dist(p.pos, at) > (0.25 if p.v > 0.0 else 0.6):
		_go(p, at, 1.4 if not dancer else 1.1, dt)
		return
	p.v = 0.0
	_turn(p, _fire, dt)
	if not _facing(p, _fire):
		pass                                     # erst hindrehen, dann hinsetzen
	elif dancer:
		f.act = "dance"
	elif i % 9 == 0:
		f.act = "drum"
	elif i % 9 == 3:
		f.act = "tell"
	elif i % 3 == 1:
		f.act = "clap"
	else:
		f.act = "sit"
	if focus == Vector3.INF and not dancer:
		return


## Alle feiern eine Weile am Feuer, auch am hellen Tag
func celebrate(secs: float) -> void:
	feast = secs


func _exit_tree() -> void:
	awake = false
