class_name WebRadioStream
extends RadioStream
## Radioempfang in der Browser-Version. Der Strom wird mit fetch geladen, in überlappenden
## Abschnitten dekodiert und ganz über Web Audio gespielt. Ein <audio>-Element taugt dafür nicht:
## Safari leitet Livestreams an Filtern und Lautstärke vorbei. Der Sender muss HTTPS können und
## fremde Seiten zulassen (CORS). Liedtitel werden nicht abgefragt.

const WAIT_S := 12.0          ## so lange darf ein Sender brauchen
const JS := """
(function () {
	if (window.ctRadio) return;
	const LEAD = 14, BODY = 30, CUT = 2;       // Rahmen: Vorlauf, neu je Abschnitt, am Ende verworfen
	const PRE = 1.6, MAX = 20, FADE = 0.004;   // Sekunden: Vorrat vor dem Start, Obergrenze, Überblendung
	const BR1 = [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320];
	const BR2 = [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160];
	let ctx = null, low = null, vol = null, url = '', job = null;
	const r = window.ctRadio = {state: 0, error: '', seams: 0, bad: 0};   // 0 aus, 1 wartet, 2 spielt, 3 gescheitert
	const sleep = (ms) => new Promise((f) => setTimeout(f, ms));
	function graph() {
		if (ctx) return;
		ctx = new (window.AudioContext || window.webkitAudioContext)();
		const high = ctx.createBiquadFilter(); high.type = 'highpass'; high.frequency.value = 170;
		low = ctx.createBiquadFilter(); low.type = 'lowpass'; low.frequency.value = 8000;
		const pre = ctx.createGain(); pre.gain.value = 1.4;
		const lim = ctx.createDynamicsCompressor();
		lim.threshold.value = -3; lim.knee.value = 0; lim.ratio.value = 20;
		lim.attack.value = 0.003; lim.release.value = 0.1;
		vol = ctx.createGain(); vol.gain.value = 0;
		high.connect(low).connect(pre).connect(lim).connect(vol).connect(ctx.destination);
		r.ctx = ctx; r.out = vol; r.in = high;
	}
	// Browser geben Ton erst nach einer Eingabe frei
	function unlock() { graph(); if (ctx.state !== 'running') ctx.resume().catch(() => {}); }
	['keydown', 'pointerdown', 'touchend'].forEach((e) => window.addEventListener(e, unlock, true));

	// MP3-Rahmen an Stelle i: Länge, Abtastrate, Töne je Rahmen
	function frame(b, i) {
		if (b[i] !== 255 || (b[i + 1] & 0xE6) !== 0xE2) return null;
		const ver = (b[i + 1] >> 3) & 3, br = b[i + 2] >> 4, sr = (b[i + 2] >> 2) & 3;
		if (ver === 1 || br === 0 || br === 15 || sr === 3) return null;
		const v1 = ver === 3, rate = [44100, 48000, 32000][sr] / (v1 ? 1 : ver === 2 ? 2 : 4);
		return {len: Math.floor((v1 ? 144000 : 72000) * (v1 ? BR1 : BR2)[br] / rate) + ((b[i + 2] >> 1) & 1), rate, spf: v1 ? 1152 : 576};
	}
	const decode = (rate, data) => new Promise((ok, no) => {
		const p = new (window.OfflineAudioContext || window.webkitOfflineAudioContext)(1, 1, rate).decodeAudioData(data, ok, no);
		if (p && p.catch) p.catch(no);
	});
	// Wo endet das Stück old[..end] im neuen Abschnitt? Erwartet wird die Stelle guess.
	function seam(old, end, now, guess, reach) {
		const n = 256;
		let best = Infinity, at = guess;
		for (let k = 0; k <= reach * 2; k++) {
			const p = guess + (k & 1 ? -(k + 1) / 2 : k / 2);
			if (p < n || p > now.length) continue;
			let e = 0;
			for (let i = 1; i <= n && e < best; i++) e += Math.abs(old[end - i] - now[p - i]);
			if (e < best) { best = e; at = p; if (e < n * 0.0005) break; }
		}
		r.seams++;
		if (best > n * 0.02) r.bad++;
		return at;
	}

	async function run(j) {
		const get = (u) => fetch(u, {signal: j.ac.signal, credentials: 'omit', cache: 'no-store'});
		// Manche Icecast-Server leiten nur Safari auf ?_ic2=<Zeit> um, und das ohne CORS-Freigabe.
		// Mit dem Zusatz gleich in der Adresse entfällt die Umleitung.
		const res = await get(j.url).catch((e) => {
			if (j.off) throw e;
			return get(j.url + (j.url.includes('?') ? '&' : '?') + '_ic2=' + Date.now());
		});
		if (!res.ok) throw new Error('Antwort ' + res.status);
		const rd = res.body.getReader();
		let raw = new Uint8Array(0), frames = [], info = null, last = null, end = 0, next = 0;
		let wait = [], stock = 0;
		// Der linke Kanal genügt: Radio Maisha sendet gegenphasig, gemischt bliebe fast nichts übrig
		const put = (pcm, rate) => {
			const f = Math.round(FADE * rate), buf = ctx.createBuffer(1, pcm.length, rate);
			buf.getChannelData(0).set(pcm);
			const s = ctx.createBufferSource(), g = ctx.createGain(), d = pcm.length / rate;
			s.buffer = buf;
			g.gain.setValueAtTime(0, next);
			g.gain.linearRampToValueAtTime(1, next + f / rate);
			g.gain.setValueAtTime(1, next + d - f / rate);
			g.gain.linearRampToValueAtTime(0, next + d);
			s.connect(g).connect(j.bus);
			s.start(next);
			next += d - f / rate;
		};
		for (;;) {
			const {done, value} = await rd.read();
			if (j.off) return;
			if (done) throw new Error('Verbindung beendet');
			const b = new Uint8Array(raw.length + value.length);
			b.set(raw); b.set(value, raw.length);
			let i = 0;
			while (i + 4 <= b.length) {
				const h = frame(b, i);
				if (!h || (info && h.rate !== info.rate)) { i++; continue; }
				if (i + h.len + 4 > b.length) break;
				if (!frame(b, i + h.len)) { i++; continue; }
				info = info || h;
				frames.push(b.slice(i, i + h.len));
				i += h.len;
			}
			raw = b.slice(i);
			if (!info && raw.length > 200000) throw new Error('kein MP3');
			while (frames.length >= LEAD + BODY + CUT) {
				const part = frames.slice(0, LEAD + BODY + CUT);
				frames = frames.slice(BODY);
				const data = new Uint8Array(part.reduce((n, x) => n + x.length, 0));
				let o = 0;
				for (const x of part) { data.set(x, o); o += x.length; }
				const pcm = (await decode(info.rate, data.buffer)).getChannelData(0);
				if (j.off) return;
				const f = Math.round(FADE * info.rate);
				const from = last ? seam(last, end, pcm, Math.max(0, end - BODY * info.spf), info.spf * 3) - f : LEAD * info.spf;
				last = pcm;
				end = pcm.length - CUT * info.spf;
				const cut = pcm.slice(Math.max(0, from), end);
				if (next < ctx.currentTime + 0.02) {
					// Noch nichts am Laufen oder Vorrat leer: erst wieder sammeln
					r.state = 1;
					wait.push(cut); stock += cut.length / info.rate;
					if (stock < PRE || ctx.state !== 'running') { if (stock > MAX) { stock -= wait.shift().length / info.rate; } continue; }
					next = ctx.currentTime + 0.08;
					for (const c of wait) put(c, info.rate);
					wait = []; stock = 0;
					r.state = 2;
				} else put(cut, info.rate);
				while (!j.off && next - ctx.currentTime > MAX) await sleep(250);
				if (j.off) return;
			}
		}
	}
	function close() {
		if (!job) return;
		job.off = true; job.ac.abort(); job.bus.disconnect(); job = null;
	}
	function open() {
		close();
		r.state = 1; r.error = '';
		const j = job = {url, off: false, ac: new AbortController(), bus: ctx.createGain()};
		j.bus.connect(r.in);
		run(j).catch((e) => {
			if (j.off) return;
			close();
			r.error = e instanceof TypeError ? 'Sender nicht erreichbar' : (e.message || 'Tonfehler');
			r.state = 3;
		});
	}
	r.play = (u) => { url = u; unlock(); open(); };
	r.stop = () => { url = ''; r.state = 0; close(); };
	r.sound = (gain, cutoff) => { if (ctx) { vol.gain.value = gain; low.frequency.value = cutoff; } };
	// Im Hintergrund steht das Spiel still, also schweigt auch das Radio; danach geht es live weiter
	document.addEventListener('visibilitychange', () => {
		if (!url) return;
		if (document.hidden) { close(); r.state = 1; } else open();
	});
})();
"""

static var _js: JavaScriptObject
var _since := 0


## Früh aufrufen, damit schon die erste Eingabe den Ton freigibt
static func prepare() -> void:
	JavaScriptBridge.eval(JS, true)
	_js = JavaScriptBridge.get_interface("ctRadio")


func start(u: String) -> void:
	# Von einer HTTPS-Seite aus ist nur HTTPS erlaubt
	url = u.replace("http://", "https://")
	_since = Time.get_ticks_msec()
	_js.play(url)


func stop() -> void:
	if not _stop:
		_stop = true
		_js.stop()


func busy() -> bool:
	if _stop:
		return false
	var st := int(_js.state)
	if st == 3:
		error = str(_js.error)
		return false
	if st == 2:
		_since = Time.get_ticks_msec()
	elif Time.get_ticks_msec() - _since > WAIT_S * 1000.0:
		error = "keine Antwort"
		return false
	return true


func join() -> void:
	stop()


func on_air() -> bool:
	return not _stop and int(_js.state) == 2


func sound(gain: float, cutoff: float) -> void:
	if not _stop:
		_js.sound(gain, cutoff)
