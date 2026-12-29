class_name Moves
extends Resource
## Bewegungen aus Aufnahmen, umgerechnet auf die Gelenke von Figure (erzeugt von tests/test_mocap.gd).
## Je Aufnahme: n = Bilder, d = n * C Werte zu 16 Bit, a = kleinster Wert je Gelenk, s = Schrittweite.
## Gangarten sind ein einzelner Doppelschritt, dazu m = Mittel je Gelenk und v = Tempo der Aufnahme.

const RATE := 24.0
## Reihenfolge der Werte; das Gegenstück beim Spiegeln steht in PAIR, das Vorzeichen in SIGN
const KEYS := [Figure.DROP, Figure.LEAN, Figure.TWIST, Figure.ROLL, Figure.HX, Figure.HY, Figure.HZ, Figure.SX, Figure.SZ,
	Figure.AL, Figure.ALZ, Figure.EL, Figure.S0, Figure.W0, Figure.P0, Figure.V0, Figure.Z0, Figure.Y0, Figure.F0, Figure.X0,
	Figure.AR, Figure.ARZ, Figure.ER, Figure.S1, Figure.W1, Figure.P1, Figure.V1, Figure.Z1, Figure.Y1, Figure.F1, Figure.X1]
const C := 31
const PAIR := [0, 1, 2, 3, 4, 5, 6, 7, 8, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]
const SIGN := [1, 1, -1, -1, 1, -1, -1, -1, 1, 1, 1, 1, 1, 1, -1, -1, 1, 1, 1, -1, 1, 1, 1, 1, 1, -1, -1, 1, 1, 1, -1]
const GAIT := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 20, 21, 22, 23]     ## Rumpf, Kopf und Arme, ohne Hände und Füße

@export var clips := {}


## Haltung zur Zeit t (Sekunden, läuft im Kreis) nach q schreiben
func pose(q: PackedFloat32Array, clip: StringName, t: float, mirror := false) -> void:
	var m: Dictionary = clips[clip]
	var n: int = m.n
	var d: PackedInt32Array = m.d
	var a: PackedFloat32Array = m.a
	var s: PackedFloat32Array = m.s
	var f := fposmod(t * RATE, n)
	var i := int(f)
	f -= i
	var o := i % n * C
	var p := (i + 1) % n * C
	for c in C:
		var w := d[o + c]
		var v := a[c] + s[c] * (w + (d[p + c] - w) * f)
		if mirror:
			q[KEYS[PAIR[c]]] = v * SIGN[c]
		else:
			q[KEYS[c]] = v


## Gangart: Rumpf, Kopf und Arme zur Stelle ph im Doppelschritt (0: linker Fuß setzt auf) mit Anteil k in q mischen.
## Rumpf und Kopf schwingen um die Haltung, die schon in q steht; swing verstärkt oder dämpft den Schwung.
func gait(q: PackedFloat32Array, clip: StringName, ph: float, swing: float, k: float) -> void:
	var g: Dictionary = clips[clip]
	var n: int = g.n
	var d: PackedInt32Array = g.d
	var s: PackedFloat32Array = g.s
	var a: PackedFloat32Array = g.a
	var m: PackedFloat32Array = g.m
	var f := ph * n
	var i := int(f)
	f -= i
	var o := i % n * C
	var p := (i + 1) % n * C
	for c: int in GAIT:
		var w := d[o + c]
		var v := (a[c] + s[c] * (w + (d[p + c] - w) * f) - m[c]) * swing
		var j: int = KEYS[c]
		if c < 9:
			q[j] += v * k
		else:
			q[j] = lerpf(q[j], m[c] + v, k)


func length(clip: StringName) -> float:
	return clips[clip].n / RATE
