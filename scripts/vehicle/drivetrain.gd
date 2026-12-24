class_name Drivetrain
extends RefCounted
## Diesel, Getriebe, Verteilergetriebe und Differenziale.

enum Mode { H2, H4, L4 }

const IDLE := 78.0            ## rad/s
const ENGINE_I := 0.38
const EFF := 0.88

var gears: Array[float] = [-3.9, 0.0, 4.1, 2.35, 1.48, 1.0, 0.78]   ## R, N, 1-5
var final := 3.9
var high := 1.2
var low := 2.6
var tq := 1.0                 ## Moment und Drehzahl gegenüber dem Diesel im Geländewagen
var rv := 1.0
var we := IDLE
var gear := 1                 ## 1 = Gang 1, 0 = Leerlauf, -1 = Rückwärts
var mode := Mode.H4
var lock := 0                 ## 0 offen, 1 Mitte, 2 Mitte + Hinterachse
var auto := true
var throttle := 0.0
var running := true
var torque_out := 0.0
var shift_t := 0.0
var hold_t := 0.0


func setup(spec: Dictionary) -> void:
	gears.assign(spec.gears)
	final = spec.final
	high = spec.high
	low = spec.low
	tq = spec.tq
	rv = spec.rev
	mode = int(spec.mode) as Mode
	lock = 0
	gear = 1
	we = IDLE * rv


func ratio() -> float:
	return gears[gear + 1] * final * (low if mode == Mode.L4 else high)


func rpm() -> float:
	return we * 60.0 / TAU


func torque_curve(w: float) -> float:
	var r := w * 60.0 / TAU / rv
	if r < 700.0:
		return tq * 190.0 * r / 700.0
	if r < 1800.0:
		return tq * lerpf(190.0, 370.0, (r - 700.0) / 1100.0)
	if r < 2800.0:
		return tq * lerpf(370.0, 330.0, (r - 1800.0) / 1000.0)
	return tq * maxf(lerpf(330.0, 200.0, (r - 2800.0) / 1400.0), 0.0) if r < 4300.0 else 0.0


func set_gear(g: int) -> void:
	g = clampi(g, -1, 5)
	if g != gear:
		gear = g
		shift_t = 0.28
		hold_t = 0.9


## Automatik: schaltet nach Fahrgeschwindigkeit, nicht nach durchdrehenden Rädern.
func auto_shift(speed: float, dt: float, brake := 0.0, radius := TruckWheel.R) -> void:
	hold_t -= dt
	if not auto or gear < 1 or hold_t > 0.0:
		return
	var xfer := final * (low if mode == Mode.L4 else high)
	var r := maxf(speed, 0.0) / radius * gears[gear + 1] * xfer * 60.0 / TAU / rv
	var up := lerpf(2100.0, 3700.0, throttle)
	var down := lerpf(1150.0, 1900.0, throttle)
	# Bergab ohne Gas hält der Gang, damit der Motor bremst
	var coast := throttle < 0.05
	if coast and gear > 1 and brake > 0.1 and r > 1500.0 and r * gears[gear] / gears[gear + 1] < 3300.0 and speed > 4.0:
		set_gear(gear - 1)
	elif r > (3900.0 if coast else up) and gear < 5:
		set_gear(gear + 1)
	elif r < down and gear > 1:
		var r2 := r * gears[gear] / gears[gear + 1]
		if r2 < up * 0.92:
			set_gear(gear - 1)


## Ein Teilschritt: verteilt das Antriebsmoment auf die Räder (0 VL, 1 VR, 2 HL, 3 HR).
func step(w: Array[TruckWheel], h: float) -> void:
	for x in w:
		x.drive = 0.0
	var g := ratio()
	var fr := (w[0].omega + w[1].omega) * 0.5
	var re := (w[2].omega + w[3].omega) * 0.5
	var four := mode != Mode.H2
	var out := (fr + re) * 0.5 if four else re
	var wi := out * g
	var tc := 0.0
	var ei := ENGINE_I * tq / rv
	var iw := w[0].inertia * (4.0 if four else 2.0)
	if gear != 0 and shift_t <= 0.0:
		var eng := maxf(we, wi)
		# Beim Anfahren greift der Wandler erst mit steigender Drehzahl, im Schub sofort.
		var cap := tq * (14.0 + 640.0 * (smoothstep(100.0, 260.0, eng / rv) if we > wi else smoothstep(IDLE * 1.02, 175.0, eng / rv)))
		if not running:
			cap = 14.0 * tq
		tc = (we - wi) / (1.0 / (9.0 * tq / rv) + h / ei + h * g * g / iw)
		tc = clampf(tc, -cap, cap)
	shift_t -= h
	var fric := (22.0 + we / rv * 0.10) * tq
	var gas := throttle if shift_t <= 0.0 else 0.0
	var te := 0.0
	if running:
		var idle := clampf((IDLE - we / rv) * 0.12, 0.0, 1.0)
		te = torque_curve(we) * maxf(gas, idle)
	we = maxf(we + (te - fric - tc) * h / ei, 0.0)
	torque_out = tc
	# Drehmomentwandler: verstärkt das Moment beim Anfahren
	var conv := 1.0 + 0.7 * clampf(1.0 - wi / maxf(we, 1.0), 0.0, 1.0) if tc > 0.0 else 1.0
	var tw := tc * g * EFF * conv
	if four:
		w[0].drive += tw * 0.25
		w[1].drive += tw * 0.25
		w[2].drive += tw * 0.25
		w[3].drive += tw * 0.25
		_couple(w, [0, 1], [2, 3], 3000.0 if lock >= 1 else 14.0, h)
	else:
		w[2].drive += tw * 0.5
		w[3].drive += tw * 0.5
	_couple(w, [0], [1], 8.0, h)
	_couple(w, [2], [3], 3000.0 if lock >= 2 else 10.0, h)


func _couple(w: Array[TruckWheel], a: Array[int], b: Array[int], k: float, h: float) -> void:
	var wa := 0.0
	var wb := 0.0
	for i in a:
		wa += w[i].omega / a.size()
	for i in b:
		wb += w[i].omega / b.size()
	var i_side := w[0].inertia * a.size()
	var t := (wa - wb) / (1.0 / k + 2.0 * h / i_side)
	for i in a:
		w[i].drive -= t / a.size()
	for i in b:
		w[i].drive += t / b.size()


func gear_name() -> String:
	return "R" if gear < 0 else ("N" if gear == 0 else str(gear))


func mode_name() -> String:
	return ["2H", "4H", "4L"][mode]
