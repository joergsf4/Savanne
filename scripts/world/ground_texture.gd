class_name GroundTexture
extends RefCounted
## Kachelbare Feinstruktur für den Boden, einmal beim Laden errechnet.


## Mittlerer Maßstab. R: zweites weiches Rauschen, G: Trockenrisse, B: Halme und Fasern, A: weiches Rauschen
static func coarse(n: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var soft := _noise(4.0 / n, 1, n)
	var soft2 := _noise(5.0 / n, 2, n)
	var cell := FastNoiseLite.new()
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cell.fractal_type = FastNoiseLite.FRACTAL_NONE
	cell.frequency = 13.0 / n
	cell.seed = 5
	cell.domain_warp_enabled = true
	cell.domain_warp_frequency = 20.0 / n
	cell.domain_warp_amplitude = 0.012 * n
	var crack := cell.get_seamless_image(n, n, false, false, 0.1, true).get_data()
	var edge := PackedByteArray()
	for v in 256:
		edge.append(int(255.0 * (1.0 - smoothstep(0.01, 0.11, v / 255.0))))
	var px := PackedByteArray()
	px.resize(n * n * 4)
	var o := 0
	for k in n * n:
		px[o] = soft2[k]
		px[o + 1] = edge[crack[k]]
		px[o + 3] = soft[k]
		o += 4
	_strokes(rng, n, 1100, 0.02, 0.07, func(k: int, v: float, _side: Vector2) -> void: px[k * 4 + 2] = maxi(px[k * 4 + 2], int(255.0 * v)))
	return _finish(px, n)


## Naher Maßstab. RG: Neigung des Reliefs in x und z, B: Kieselfläche mit eigener Helligkeit, A: Halme/Körnung
static func fine(n: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 815
	var px := PackedByteArray()
	px.resize(n * n * 4)
	var grain := _noise(26.0 / n, 3, n)
	for k in n * n:
		px[k * 4] = 128
		px[k * 4 + 1] = 128
		px[k * 4 + 3] = 70 + grain[k] / 3
	_strokes(rng, n, 900, 0.03, 0.09, func(k: int, v: float, side: Vector2) -> void:
		px[k * 4] = int(127.5 + side.x * 90.0)
		px[k * 4 + 1] = int(127.5 + side.y * 90.0)
		px[k * 4 + 3] = int(170.0 + 85.0 * v))
	# Kantige Kiesel: viele kleine, wenige große. Kleine sind heller markiert und tauchen
	# im Shader schon bei wenig Schotter auf, große nur in dichten Haufen.
	for i in 1500:
		var big := pow(rng.randf(), 5.0)
		var r := (0.0034 + 0.0110 * big) * n
		var c := Vector2(rng.randf(), rng.randf()) * n
		var rot := rng.randf() * TAU
		var sx := rng.randf_range(0.7, 1.0)
		var tone := clampf(rng.randf_range(0.55, 1.0) - big * 0.25, 0.4, 1.0)
		var edges := float(rng.randi_range(4, 7))
		var q := ceili(r)
		for y in range(-q, q + 1):
			for x in range(-q, q + 1):
				var v := Vector2(x, y).rotated(rot)
				v.x /= sx
				# Vieleck mit geraden Kanten, oben flach, zum Rand hin schräg
				var d := v.length() * cos(fposmod(v.angle(), TAU / edges) - PI / edges) / (r * 0.87)
				if d > 1.0:
					continue
				var k := (posmod(int(c.y) + y, n) * n + posmod(int(c.x) + x, n)) * 4
				var g := Vector2(x, y).normalized() * -smoothstep(0.35, 0.9, d)
				px[k] = int(127.5 + g.x * 127.0)
				px[k + 1] = int(127.5 + g.y * 127.0)
				px[k + 2] = int(255.0 * tone)
				px[k + 3] = 110
	return _finish(px, n)


## Kurze gebogene Striche; f(Pixel, Helligkeit, Querrichtung mit Vorzeichen)
static func _strokes(rng: RandomNumberGenerator, n: int, count: int, short: float, long: float, f: Callable) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var l := int(rng.randf_range(short, long) * n)
		var p := Vector2(rng.randf(), rng.randf()) * n
		var bend := rng.randf_range(-0.6, 0.6) / maxf(l, 1.0)
		var v := rng.randf_range(0.4, 1.0)
		for s in l:
			var dir := Vector2.from_angle(a + bend * s)
			p += dir
			var side := dir.orthogonal()
			for e: float in [-0.5, 0.5]:
				var q := p + side * e
				f.call(posmod(int(q.y), n) * n + posmod(int(q.x), n), v, side * -signf(e))


static func _finish(px: PackedByteArray, n: int) -> ImageTexture:
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, px)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _noise(freq: float, sd: int, n: int) -> PackedByteArray:
	var f := FastNoiseLite.new()
	f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = freq * 2.0
	f.seed = sd
	f.fractal_octaves = 4
	# Weich genug, um es halb so fein zu rechnen
	var img := f.get_seamless_image(n / 2, n / 2, false, false, 0.25)
	img.resize(n, n, Image.INTERPOLATE_BILINEAR)
	return img.get_data()
