class_name RadioStream
extends RefCounted
## Empfängt einen MP3-Strom in einem eigenen Thread und legt fertige Töne in eine Warteschlange.
## Godot kann MP3 nur am Stück lesen. Deshalb wird in kurzen Abschnitten dekodiert, die sich
## überlappen; die Nahtstelle wird über gleiche Töne gefunden und ist nicht zu hören.

const LEAD := 14              ## Rahmen Vorlauf je Abschnitt (MP3 greift auf frühere Rahmen zurück)
const BODY := 22              ## neue Rahmen je Abschnitt
const MAX_QUEUE := 25.0       ## Sekunden, danach wird gewartet
const BR1: Array[int] = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320]
const BR2: Array[int] = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160]
const RATES: Array[int] = [44100, 48000, 32000]

var url := ""
var rate := 0                 ## Abtastrate, 0 solange nichts dekodiert ist
var error := ""               ## Klartext, wenn der Empfang scheitert
var _title := ""
var _out: Array[PackedVector2Array] = []
var _queued := 0
var _mx := Mutex.new()
var _th := Thread.new()
var _stop := false
# nur im Thread
var _raw := PackedByteArray()
var _frames: Array[PackedByteArray] = []
var _tail := PackedVector2Array()
var _shift := -1


func start(u: String) -> void:
	url = u
	_th.start(_run)


func stop() -> void:
	_stop = true


func busy() -> bool:
	return _th.is_alive()


func join() -> void:
	_stop = true
	if _th.is_started():
		_th.wait_to_finish()


func seconds() -> float:
	_mx.lock()
	var s := float(_queued) / rate if rate > 0 else 0.0
	_mx.unlock()
	return s


func title() -> String:
	_mx.lock()
	var t := _title
	_mx.unlock()
	return t


## Höchstens n Töne abholen
func take(n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	_mx.lock()
	while o.size() < n and not _out.is_empty():
		var want := n - o.size()
		if _out[0].size() <= want:
			o.append_array(_out.pop_front())
		else:
			o.append_array(_out[0].slice(0, want))
			_out[0] = _out[0].slice(want)
	_queued -= o.size()
	_mx.unlock()
	return o


func _run() -> void:
	var u := url
	for hop in 5:
		var next := _receive(u)
		if next == "" or _stop:
			return
		u = next
	error = "zu viele Umleitungen"


## Liefert bei einer Umleitung die neue Adresse, sonst "".
func _receive(u: String) -> String:
	var tls := u.begins_with("https://")
	var rest := u.trim_prefix("https://").trim_prefix("http://")
	var cut := rest.find("/")
	var host := rest if cut < 0 else rest.substr(0, cut)
	var path := "/" if cut < 0 else rest.substr(cut)
	var port := 443 if tls else 80
	var colon := host.rfind(":")
	if colon > 0:
		port = host.substr(colon + 1).to_int()
		host = host.substr(0, colon)
	# Eigene Verbindung statt HTTPClient: der verwirft Ströme ohne Längenangabe.
	# Mit HTTP/1.0 schicken Sender die Töne unverpackt am Stück.
	var tcp := StreamPeerTCP.new()
	var peer: StreamPeer = tcp
	var ssl: StreamPeerTLS = null
	var last := Time.get_ticks_msec()
	if tcp.connect_to_host(host, port) != OK:
		error = "keine Verbindung"
		return ""
	var head := PackedByteArray()
	var sent := false
	var ready := false
	var meta := 0                 # Bytes zwischen zwei Titelangaben
	var left := 0
	var need := 0
	var meta_buf := PackedByteArray()
	while not _stop:
		tcp.poll()
		var ts := tcp.get_status()
		if Time.get_ticks_msec() - last > 12000:
			error = "keine Antwort"
			break
		if ts == StreamPeerTCP.STATUS_CONNECTING:
			OS.delay_msec(10)
			continue
		if ts != StreamPeerTCP.STATUS_CONNECTED:
			error = "Sendung beendet" if ready else "keine Verbindung"
			break
		if tls:
			if ssl == null:
				ssl = StreamPeerTLS.new()
				if ssl.connect_to_stream(tcp, host) != OK:
					error = "keine sichere Verbindung"
					break
				peer = ssl
			ssl.poll()
			if ssl.get_status() == StreamPeerTLS.STATUS_HANDSHAKING:
				OS.delay_msec(10)
				continue
			if ssl.get_status() != StreamPeerTLS.STATUS_CONNECTED:
				error = "Sendung beendet" if ready else "keine sichere Verbindung"
				break
		if not sent:
			sent = true
			var hp := host if port == (443 if tls else 80) else "%s:%d" % [host, port]
			peer.put_data(("GET %s HTTP/1.0\r\nHost: %s\r\nUser-Agent: Mozilla/5.0 (compatible; WebRadio)\r\nAccept: audio/mpeg, */*\r\nIcy-MetaData: 1\r\nConnection: close\r\n\r\n" % [path, hp]).to_utf8_buffer())
		var n := peer.get_available_bytes()
		if n <= 0:
			OS.delay_msec(15)
			continue
		var got: Array = peer.get_partial_data(mini(n, 32768))
		var b: PackedByteArray = got[1]
		if got[0] != OK or b.is_empty():
			error = "Sendung beendet"
			break
		last = Time.get_ticks_msec()
		if not ready:
			head.append_array(b)
			var e := _head_end(head)
			if e < 0:
				if head.size() > 65536:
					error = "unverständliche Antwort"
					break
				continue
			ready = true
			b = head.slice(e)
			var lines := head.slice(0, e).get_string_from_ascii().split("\r\n")
			var h := {}
			for l in lines:
				var k := l.find(":")
				if k > 0:
					h[l.substr(0, k).strip_edges().to_lower()] = l.substr(k + 1).strip_edges()
			var code := lines[0].get_slice(" ", 1).to_int()
			if code in [301, 302, 303, 307, 308] and h.has("location"):
				tcp.disconnect_from_host()
				var to: String = h.location
				if to.begins_with("http"):
					return to
				return "%s%s:%d%s%s" % ["https://" if tls else "http://", host, port, "" if to.begins_with("/") else "/", to]
			if code != 200:
				error = "Sender antwortet nicht (%d)" % code
				break
			var kind: String = str(h.get("content-type", "audio/mpeg")).to_lower()
			if not ("mpeg" in kind or "mp3" in kind):
				error = "kein MP3-Strom"
				break
			meta = str(h.get("icy-metaint", "0")).to_int()
			left = meta
		if meta <= 0:
			_raw.append_array(b)
		else:
			var i := 0
			while i < b.size():
				if left > 0:
					var m := mini(left, b.size() - i)
					_raw.append_array(b.slice(i, i + m))
					left -= m
					i += m
				elif need == 0:
					need = b[i] * 16
					i += 1
					meta_buf.clear()
					if need == 0:
						left = meta
				else:
					var m := mini(need, b.size() - i)
					meta_buf.append_array(b.slice(i, i + m))
					need -= m
					i += m
					if need == 0:
						left = meta
						_read_title(meta_buf)
		_split()
		while _frames.size() >= LEAD + BODY and not _stop:
			_decode()
		while seconds() > MAX_QUEUE and not _stop:
			OS.delay_msec(50)
			last = Time.get_ticks_msec()
	tcp.disconnect_from_host()
	return ""


## Stelle hinter der Leerzeile, die den Kopf der Antwort beendet
func _head_end(b: PackedByteArray) -> int:
	for i in range(3, b.size()):
		if b[i] == 10 and b[i - 1] == 13 and b[i - 2] == 10 and b[i - 3] == 13:
			return i + 1
	return -1


func _read_title(b: PackedByteArray) -> void:
	var t := b.get_string_from_utf8()
	var a := t.find("StreamTitle='")
	if a < 0:
		return
	a += 13
	var e := t.find("';", a)
	_mx.lock()
	_title = t.substr(a, (e if e >= 0 else t.length()) - a).strip_edges()
	_mx.unlock()


## Länge des Rahmens an Stelle i, 0 wenn dort keiner beginnt
func _frame_len(i: int) -> int:
	var b1 := _raw[i + 1]
	if _raw[i] != 0xFF or (b1 & 0xE0) != 0xE0 or (b1 & 0x06) != 0x02:
		return 0
	var ver := (b1 >> 3) & 3          # 3 = MPEG 1, 2 = MPEG 2, 0 = MPEG 2.5
	var br := _raw[i + 2] >> 4
	var sr := (_raw[i + 2] >> 2) & 3
	if ver == 1 or br == 0 or br == 15 or sr == 3:
		return 0
	var hz := RATES[sr] >> (0 if ver == 3 else (1 if ver == 2 else 2))
	var kb := BR1[br] if ver == 3 else BR2[br]
	return (144000 if ver == 3 else 72000) * kb / hz + ((_raw[i + 2] >> 1) & 1)


func _rate_of(f: PackedByteArray) -> int:
	var ver := (f[1] >> 3) & 3
	return RATES[(f[2] >> 2) & 3] >> (0 if ver == 3 else (1 if ver == 2 else 2))


func _split() -> void:
	var i := 0
	while i + 4 <= _raw.size():
		var n := _frame_len(i)
		if n == 0:
			i += 1
			continue
		if i + n + 4 > _raw.size():
			break
		if _frame_len(i + n) == 0:
			i += 1
			continue
		_frames.append(_raw.slice(i, i + n))
		i += n
	_raw = _raw.slice(i)


func _decode() -> void:
	var hz := _rate_of(_frames[0])
	var per := 1152 if ((_frames[0][1] >> 3) & 3) == 3 else 576
	var b := PackedByteArray()
	for i in LEAD + BODY:
		b.append_array(_frames[i])
	_frames = _frames.slice(BODY)
	var s := AudioStreamMP3.load_from_buffer(b)
	if s == null:
		return
	var p := s.instantiate_playback()
	p.start(0.0)
	# 1:1 abspielen, ohne Umrechnung auf die Rate des Mischers
	var all: PackedVector2Array = p.mix_audio(AudioServer.get_mix_rate() / float(hz) * 1.000000001, (LEAD + BODY) * per)
	var body := BODY * per
	var at := _seam(all, per)
	var end := mini(at + body, all.size())
	if end <= at:
		return
	var o := all.slice(at, end)
	_tail = o.slice(-96)
	_mx.lock()
	rate = hz
	_out.append(o)
	_queued += o.size()
	_mx.unlock()


## Wo im neuen Abschnitt geht es nach dem zuletzt gelieferten Ton weiter?
func _seam(all: PackedVector2Array, per: int) -> int:
	if _tail.size() < 96:
		return (LEAD - 4) * per
	if _shift >= 0 and _same(all, _shift):
		return _shift + 96
	for i in range(0, all.size() - 96):
		if absf(all[i].x - _tail[0].x) < 0.0005 and _same(all, i):
			_shift = i
			return i + 96
	return (_shift + 96) if _shift >= 0 else (LEAD - 4) * per


func _same(all: PackedVector2Array, at: int) -> bool:
	if at + 96 > all.size():
		return false
	var loud := 0.0
	for k in 96:
		if absf(all[at + k].x - _tail[k].x) > 0.002 or absf(all[at + k].y - _tail[k].y) > 0.002:
			return false
		loud = maxf(loud, absf(_tail[k].x) + absf(_tail[k].y))
	return loud > 0.002 or at == _shift
