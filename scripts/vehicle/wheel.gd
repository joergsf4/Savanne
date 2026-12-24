class_name TruckWheel
extends RefCounted
## Zustand eines Rades: Federung, Reifenbürste, Drehzahl, Einsinken.

const R := 0.40              ## Geländewagen und Anhänger

var r := R                   ## Halbmesser dieses Rades
var pos := Vector3.ZERO      ## Radmitte in Ruhelage (lokal)
var front := false
var side := 1.0
var steer := 0.0
var omega := 0.0             ## rad/s, positiv = vorwärts
var inertia := 1.7
var comp := 0.0              ## Einfederung über Ruhelage (m)
var hub := 0.0               ## geglättete Radhöhe
var load_n := 0.0
var contact := false
var point := Vector3.ZERO
var normal := Vector3.UP
var body: RigidBody3D        ## bewegliches Objekt unter dem Rad
var surface := 0
var sink := 0.0
var bog := 0.0               ## Tiefe der Schlüsselstelle unter dem Rad
var trial := ""
var dug := 0.0               ## wie weit sich das Rad eingegraben hat (0 bis 1)
var zx := 0.0
var zy := 0.0
var slip := 0.0
var angle := 0.0             ## Rollwinkel für die Anzeige
var mu := 0.7
var brake := 0.0
var roll_res := 0.0
var plow := 0.0              ## Kraft, mit der weicher Boden den Wagen festhält
var drive := 0.0
var vx := 0.0
var vy := 0.0
var fx := 0.0
var fy := 0.0
var fwd := Vector3.FORWARD
var right := Vector3.RIGHT


## Bürstenmodell: Haften im Stand ohne Kriechen, weicher Übergang ins Gleiten.
func tyre(h: float) -> Vector2:
	if not contact or load_n < 1.0:
		zx = 0.0
		zy = 0.0
		slip = 0.0
		return Vector2.ZERO
	var tread := omega * r
	var sx := tread - vx
	var sy := -vy
	var tr := absf(tread) * h
	zx = (zx + sx * h) / (1.0 + tr / 0.30)
	zy = (zy + sy * h) / (1.0 + tr / 0.42)
	var kx := 13.0 * load_n / 0.30
	var ky := 9.0 * load_n / 0.42
	var damp := 0.9 * load_n / (1.0 + absf(vx) * 0.6)
	var f := Vector2(kx * zx + damp * sx, ky * zy + damp * sy)
	slip = Vector2(sx, sy).length()
	var lim := mu * load_n * (0.80 + 0.20 * exp(-slip * 0.6))
	var l := f.length()
	if l > 0.001:
		f *= lim * tanh(l / lim) / l
	var zl := Vector2(kx * zx, ky * zy).length()
	if zl > lim * 2.0:
		zx *= lim * 2.0 / zl
		zy *= lim * 2.0 / zl
	return f
