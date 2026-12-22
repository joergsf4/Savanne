extends Node
## Alle erzeugten Klänge: hörbar, nicht übersteuert, Schleifen ohne Knackser.

var runner: Node


func run() -> void:
	var a := AudioKit.new()
	add_child(a)
	var all := a._one.duplicate()
	for n: String in a._p:
		all[n] = (a._p[n] as AudioStreamPlayer).stream
	for n: String in all:
		var w: AudioStreamWAV = all[n]
		var c := w.data.size() / 2
		var peak := 0
		var clip := 0
		var e := 0.0
		var step := 0
		for i in c:
			var s := w.data.decode_s16(i * 2)
			peak = maxi(peak, absi(s))
			clip += 1 if absi(s) >= 31990 else 0
			e += float(s) * s
			if i > 0:
				step = maxi(step, absi(s - w.data.decode_s16(i * 2 - 2)))
		var seam := absi(w.data.decode_s16(0) - w.data.decode_s16(c * 2 - 2)) if w.loop_mode != AudioStreamWAV.LOOP_DISABLED else 0
		runner.check(peak > 600 and clip < c / 200 and seam <= step + 200, "%s: %.2f s, Spitze %d, RMS %d, übersteuert %d, Naht %d (max. Sprung %d)" % [n, float(c) / w.mix_rate, peak, sqrt(e / c), clip, seam, step])
