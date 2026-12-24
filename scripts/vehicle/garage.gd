class_name Garage
extends RefCounted
## Die Fahrzeuge: Werte, Plätze, Preise. Alles, was in einer Zeile fehlt, gilt wie beim Geländewagen.
## Bremsen, Dämpfer und Anschläge wachsen mit der Masse, damit jedes Fahrzeug stimmig bleibt.

const ORDER: Array[String] = ["gelaende", "motorrad", "safari", "pickup", "bus", "berge"]
const BONUS := 1.25            ## Zuschlag im passenden Fahrzeug
const REF_MASS := 2100.0

const BASE := {
	"name": "Geländewagen", "short": "Geländewagen", "cost": 0, "rep": 0,
	"text": "Der treue Alleskönner. Winde, Sperren, Anhänger und Platz für jeden Auftrag.",
	"good": "kann alles ordentlich", "bad": "nirgends der Beste",
	# Karosserie und Fahrwerk
	"mass": 2100.0, "inertia": Vector3(3300, 3700, 1150), "com": Vector3(0, 0.27, -0.05), "load_com": Vector3(0, 0.85, 1.2),
	"spring": [41000.0, 41000.0], "damp": 1.0, "droop": 0.16, "bump": 0.15, "arb": [10500.0, 6000.0],
	"r": 0.40, "wheel_i": 1.7, "track": 0.78, "axles": [-1.375, 1.375], "wheel": "", "tread": 1.0,
	"boxes": [[Vector3(1.68, 0.62, 4.3), Vector3(0, 0.42, 0)], [Vector3(1.5, 0.72, 2.6), Vector3(0, 1.13, 0.74)]],
	"steer": 0.60, "steer_fade": 11.0, "drag": 1.0, "grip": 1.0, "frail": 1.0, "bog": 1.0, "wade": 1.0, "bike": false, "level": true,
	# Antrieb: Moment und Drehzahl als Vielfaches des Diesels im Geländewagen
	"tq": 1.0, "rev": 1.0, "gears": [-3.9, 0.0, 4.1, 2.35, 1.48, 1.0, 0.78], "final": 3.9, "high": 1.2, "low": 2.6,
	"modes": [0, 1, 2], "mode": 1, "locks": 2, "use": 1.6, "tank": 60.0, "tank_up": 35.0, "winch": [27000.0, 42000.0], "winch_at": Vector3(0, 0.36, -2.36),
	"hitch": Vector3(0, 0.20, 2.34), "tame": 1.0, "rack": Vector3.ZERO, "rack_scale": Vector3.ONE, "roof": false,
	# Punkte an Bord: Fahrer, Mitfahrer der Reihe nach, Ladung je Lieferung
	"driver": Vector3(-0.4, 0.74, 0.1), "seats": [Vector3(0.4, 0.74, 0.1), Vector3(0.35, 0.71, 0.84), Vector3(-0.40, 0.71, 0.84)],
	"pet": Vector3(0.12, 0.04, 0), "pet_turn": 1.0,   ## liegendes Tier: Versatz zur Ladung, Kopfdrehung
	"beds": [Vector3(0, 0.78, 1.38)], "eye_hood": Vector3(0, 1.12, -0.85), "eye": Vector3(-0.38, 1.235, 0.06), "look": -0.05, "cam": [7.4, 8.5, 11.0],
	"lamps": Vector3(0.6, 0.6, -2.2), "dial": 140.0, "rev_top": 5000.0,
	# Was hineinpasst: Fahrgast-Aufträge und Personen, Lieferungen und Gewicht
	"rides": 1, "people": 5, "loads": 1, "cargo": 700.0, "share": false,
	"best": [], "pace": 1.0, "calm": 1.0, "sound": [1.0, 1.0, "engine"], "horn": 1.0,
}

const CARS := {
	"gelaende": {"level": false, "pet": Vector3(0.12, -0.08, 0.10)},
	"motorrad": {
		"name": "Motorrad", "short": "Motorrad", "cost": 900, "rep": 10,
		"text": "Leichte Enduro für eilige Sachen. Kommt überall durch, wo der Weg schmal ist.",
		"good": "schnell, wendig, sparsam", "bad": "kein Anhänger, keine Winde, fällt bei harten Stürzen um",
		"mass": 230.0, "inertia": Vector3(46, 40, 20), "com": Vector3(0, 0.28, 0.02), "load_com": Vector3(0, 0.62, 0.45),
		"spring": [6200.0, 6800.0], "damp": 1.05, "droop": 0.15, "bump": 0.15, "arb": [0.0, 0.0],
		"r": 0.34, "wheel_i": 0.30, "track": 0.05, "axles": [-0.74, 0.72], "wheel": "spoke", "tread": 0.38,
		"boxes": [[Vector3(0.34, 0.55, 1.55), Vector3(0, 0.42, 0.0)], [Vector3(0.42, 0.70, 0.45), Vector3(0, 1.0, 0.12)]],
		"steer": 0.62, "steer_fade": 9.0, "drag": 0.28, "frail": 1.5, "bog": 0.85, "wade": 1.4, "bike": true,
		"tq": 0.108, "rev": 2.2, "gears": [-1.6, 0.0, 2.9, 1.95, 1.42, 1.12, 0.92], "final": 6.4, "high": 1.0, "low": 1.0,
		"modes": [0], "mode": 0, "locks": 0, "use": 0.35, "tank": 12.0, "tank_up": 6.0, "winch": [0.0, 0.0], "hitch": Vector3.INF,
		"driver": Vector3(0, 0.62, 0.14), "seats": [Vector3(0, 0.66, 0.52)], "beds": [Vector3(0, 0.60, 0.74)],
		"eye_hood": Vector3(0, 1.02, -0.42), "eye": Vector3(0, 1.30, 0.16), "look": -0.26, "cam": [5.2, 5.2, 5.2],
		"lamps": Vector3(0.05, 0.68, -0.72), "dial": 160.0, "rev_top": 10000.0,
		"rides": 1, "people": 1, "loads": 1, "cargo": 100.0, "share": true,
		"best": ["medicine", "light"], "pace": 1.12, "sound": [1.0, 0.85, "engine_bike"], "horn": 1.34,
	},
	"safari": {
		"name": "Safariwagen", "short": "Safariwagen", "cost": 1400, "rep": 20,
		"text": "Offenes Dach, drei gestufte Sitzreihen. Die Tiere kennen ihn und bleiben gelassen.",
		"good": "Tiere bleiben ruhiger, sechs Gäste", "bad": "hoher Schwerpunkt, kaum Ladefläche",
		"mass": 2350.0, "inertia": Vector3(4300, 4600, 1450), "com": Vector3(0, 0.40, 0.10), "load_com": Vector3(0, 1.05, 0.75),
		"spring": [40000.0, 45000.0], "arb": [12500.0, 8000.0], "axles": [-1.55, 1.55],
		"boxes": [[Vector3(1.70, 0.62, 4.75), Vector3(0, 0.42, 0.08)], [Vector3(1.5, 1.05, 2.9), Vector3(0, 1.25, 0.75)]],
		"tq": 0.92, "final": 4.2, "drag": 1.35, "tank": 70.0, "winch_at": Vector3(0, 0.36, -2.535), "hitch": Vector3(0, 0.20, 2.66),
		"driver": Vector3(-0.4, 0.74, -0.08), "seats": [Vector3(0.4, 0.74, -0.08), Vector3(0.42, 0.96, 0.86), Vector3(-0.42, 0.96, 0.86), Vector3(0.42, 1.14, 1.68), Vector3(-0.42, 1.14, 1.68), Vector3(0.0, 1.14, 1.68)],
		"pet": Vector3(0.12, 0.04, 0.03), "pet_turn": 0.0, "beds": [Vector3(0, 0.66, 2.10)], "eye_hood": Vector3(0, 1.14, -1.02), "eye": Vector3(-0.38, 1.235, -0.12), "cam": [7.9, 8.9, 11.6],
		"lamps": Vector3(0.6, 0.6, -2.38), "rides": 1, "people": 6, "loads": 1, "cargo": 150.0,
		"best": ["safari"], "pace": 0.95, "calm": 0.62, "sound": [0.96, 1.0, "engine"], "horn": 0.94,
	},
	"pickup": {
		"name": "Pickup", "short": "Pickup", "cost": 1600, "rep": 25,
		"text": "Lange Pritsche und kräftige Kupplung. Nimmt zwei Lieferungen auf einmal mit.",
		"good": "zwei Lieferungen zugleich, zieht Anhänger ruhig", "bad": "unbeladen unruhiges Heck, nur ein Mitfahrer",
		"mass": 1880.0, "inertia": Vector3(3500, 3800, 980), "com": Vector3(0, 0.25, -0.28), "load_com": Vector3(0, 0.72, 1.15),
		"spring": [38000.0, 58000.0], "arb": [11000.0, 3500.0], "axles": [-1.55, 1.55], "damp": 0.95,
		"boxes": [[Vector3(1.70, 0.62, 4.95), Vector3(0, 0.42, 0.12)], [Vector3(1.5, 0.62, 1.35), Vector3(0, 1.10, -0.18)]],
		"tq": 1.08, "final": 3.75, "tank": 70.0, "winch_at": Vector3(0, 0.36, -2.52), "hitch": Vector3(0, 0.20, 2.72), "tame": 1.8,
		"driver": Vector3(-0.4, 0.74, -0.075), "seats": [Vector3(0.4, 0.74, -0.075)],
		"beds": [Vector3(0, 0.62, 1.02), Vector3(0, 0.62, 1.96)], "eye_hood": Vector3(0, 1.12, -1.02), "eye": Vector3(-0.38, 1.235, -0.115), "cam": [7.9, 8.9, 11.6],
		"lamps": Vector3(0.62, 0.55, -2.36), "rides": 1, "people": 1, "loads": 2, "cargo": 1100.0,
		"best": ["delivery", "trailer"], "pace": 1.0, "sound": [1.08, 1.0, "engine"], "horn": 1.06,
	},
	"bus": {
		"name": "Kleinbus", "short": "Kleinbus", "cost": 1800, "rep": 30,
		"text": "Ein bunter Matatu. Fährt zwei Gruppen zugleich und wiegt sie weich über die Piste.",
		"good": "zwei Fahrgast-Aufträge zugleich, weiche Federung", "bad": "nur Heckantrieb, wenig Bodenfreiheit, keine Winde",
		"mass": 2000.0, "inertia": Vector3(3900, 4100, 1200), "com": Vector3(0, 0.26, 0.05), "load_com": Vector3(0, 0.70, 0.60),
		"spring": [27000.0, 29000.0], "damp": 0.86, "droop": 0.12, "bump": 0.13, "arb": [13500.0, 7000.0],
		"r": 0.34, "wheel_i": 1.2, "track": 0.74, "axles": [-1.30, 1.30], "wheel": "road", "tread": 0.8,
		"boxes": [[Vector3(1.68, 0.70, 4.55), Vector3(0, 0.36, 0.02)], [Vector3(1.55, 0.90, 4.1), Vector3(0, 1.13, 0.16)]],
		"steer": 0.66, "drag": 1.0, "bog": 1.15, "frail": 1.1,
		"tq": 0.82, "final": 3.35, "high": 1.2, "modes": [0], "mode": 0, "locks": 0, "use": 1.4, "tank": 65.0, "winch": [0.0, 0.0], "hitch": Vector3.INF,
		"rack": Vector3(0, 0.20, 0.10),
		"driver": Vector3(-0.40, 0.72, -1.22), "seats": [Vector3(0.45, 0.70, -0.32), Vector3(-0.45, 0.70, -0.32), Vector3(0.45, 0.70, 0.50), Vector3(-0.45, 0.70, 0.50), Vector3(0.0, 0.70, 0.50), Vector3(0.40, 0.72, -1.22)],
		"beds": [Vector3(0, 0.42, 1.55)], "eye_hood": Vector3(0, 1.20, -1.95), "eye": Vector3(-0.38, 1.215, -1.26), "cam": [7.8, 7.8, 7.8],
		"lamps": Vector3(0.6, 0.42, -2.22), "rides": 2, "people": 8, "loads": 1, "cargo": 300.0,
		"best": ["passenger"], "pace": 0.98, "sound": [1.18, 0.9, "engine"], "horn": 1.18,
	},
	"berge": {
		"name": "Bergetruck", "short": "Bergetruck", "cost": 3000, "rep": 45,
		"text": "Kran, Seiltrommel und grobe Reifen. Zieht heraus, was sonst liegen bleibt.",
		"good": "stärkste Winde, große Räder für Morast und tiefes Wasser", "bad": "langsam, durstig, harte Federung",
		"mass": 4600.0, "inertia": Vector3(9800, 10600, 3300), "com": Vector3(0, 0.36, -0.10), "load_com": Vector3(0, 1.05, 0.95),
		"spring": [120000.0, 128000.0], "damp": 1.05, "droop": 0.20, "bump": 0.18, "arb": [33000.0, 21000.0],
		"r": 0.52, "wheel_i": 7.5, "track": 0.90, "axles": [-1.60, 1.60], "wheel": "heavy", "tread": 1.35,
		"boxes": [[Vector3(1.96, 0.70, 5.2), Vector3(0, 0.55, 0.05)], [Vector3(1.85, 1.25, 1.65), Vector3(0, 1.50, -1.70)], [Vector3(1.0, 1.0, 1.0), Vector3(0, 1.3, 0.1)]],
		"steer": 0.62, "drag": 2.9, "grip": 1.08, "frail": 0.55, "bog": 0.50, "wade": 0.45,
		"tq": 2.0, "rev": 0.72, "final": 8.0, "low": 2.4, "use": 3.0, "tank": 120.0, "tank_up": 50.0, "winch": [60000.0, 75000.0], "winch_at": Vector3(0, 0.40, -2.86),
		"hitch": Vector3(0, 0.12, 2.86), "tame": 2.0,
		"driver": Vector3(-0.40, 1.18, -1.72), "seats": [Vector3(0.40, 1.18, -1.72)],
		"beds": [Vector3(0, 0.90, 1.62)], "eye_hood": Vector3(0, 1.66, -2.70), "eye": Vector3(-0.38, 1.675, -1.76), "cam": [9.6, 10.6, 13.0],
		"lamps": Vector3(0.72, 0.48, -2.72), "dial": 120.0, "rev_top": 4000.0, "rides": 1, "people": 1, "loads": 1, "cargo": 1500.0,
		"best": ["winch", "offroad"], "pace": 0.78, "sound": [0.70, 1.25, "engine"], "horn": 0.62,
	},
}

static var _full: Dictionary = {}


static func spec(kind: String) -> Dictionary:
	if not CARS.has(kind):
		kind = "gelaende"
	if not _full.has(kind):
		var d := BASE.duplicate(true)
		d.merge(CARS[kind] as Dictionary, true)
		d["kind"] = kind
		d["roof"] = kind in ["gelaende", "bus"]
		_full[kind] = d
	return _full[kind]


static func model(kind: String) -> VehicleModel:
	match kind:
		"motorrad":
			return BikeModel.new()
		"safari":
			return SafariModel.new()
		"pickup":
			return PickupModel.new()
		"bus":
			return BusModel.new()
		"berge":
			return RecoveryModel.new()
	return TruckModel.new()


## Warum dieses Fahrzeug den Auftrag nicht kann, "" wenn es geht
static func cant(kind: String, q: Quest) -> String:
	var s := spec(kind)
	var d := q.demand()
	var why := ""
	if d.crew and (s.seats as Array).size() < 3:
		why = "zu wenig Plätze für die Wildhüter"
	elif d.hitch and (s.hitch as Vector3) == Vector3.INF:
		why = "keine Anhängerkupplung"
	elif d.winch and float(s.winch[0]) <= 0.0:
		why = "keine Winde"
	elif int(d.people) > int(s.people):
		why = "nur %d Mitfahrer" % s.people if int(s.people) > 1 else "nur ein Mitfahrer"
	elif d.animal and s.bike:
		why = "kein Platz für ein Tier"
	elif float(d.kg) > float(s.cargo):
		why = "höchstens %d kg Ladung" % int(s.cargo)
	elif int(d.mode) > 0 and not int(d.mode) in (s.modes as Array):
		why = "keine Untersetzung"
	elif int(d.lock) > int(s.locks):
		why = "keine Sperren"
	return "" if why == "" else "Geht mit dem %s nicht: %s" % [s.short, why]


static func fits_best(kind: String, q: Quest) -> bool:
	var best: Array = spec(kind).best
	return q.tags().any(func(t: String) -> bool: return t in best)


## Fahrzeuge, die für den Auftrag Zuschlag bringen
static func ideal(q: Quest) -> Array[String]:
	var out: Array[String] = []
	for k in ORDER:
		if fits_best(k, q) and cant(k, q) == "":
			out.append(k)
	return out


## Passen diese Aufträge zusammen ins Fahrzeug? Gezählt werden Fahrgäste und Ladung.
static func room(kind: String, l: Array[Quest]) -> bool:
	var s := spec(kind)
	var rides := 0
	var people := 0
	var loads := 0
	var kg := 0.0
	for q in l:
		var k := q.slots()
		var d := q.demand()
		if "seat" in k:
			rides += 1
			people += int(d.people)
		if "bed" in k:
			loads += 1
			kg += float(d.kg)
	if s.share and rides + loads > 1:
		return false
	return rides <= int(s.rides) and people <= int(s.people) and loads <= int(s.loads) and kg <= float(s.cargo)
