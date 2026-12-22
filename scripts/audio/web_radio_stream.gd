class_name WebRadioStream
extends RadioStream
## Radioempfang in der Browser-Version. Den Strom spielt der Browser selbst ab (<audio>),
## Klangfilter und Lautstärke laufen über Web Audio. Der Sender muss HTTPS können und
## fremde Seiten zulassen (CORS). Liedtitel gibt der Browser nicht heraus.

const WAIT_S := 12.0          ## so lange darf ein Sender brauchen
const JS := """
(function () {
	if (window.ctRadio) return;
	const a = new Audio();
	a.crossOrigin = 'anonymous';
	a.preload = 'none';
	let ctx = null, low = null, vol = null, url = '';
	const r = window.ctRadio = {state: 0, error: ''};   // 0 aus, 1 wartet, 2 spielt, 3 gescheitert
	const fail = (e) => { if (url && r.state !== 3) { r.state = 3; r.error = e; } };
	function graph() {
		if (ctx) return;
		ctx = new (window.AudioContext || window.webkitAudioContext)();
		const src = ctx.createMediaElementSource(a);
		const high = ctx.createBiquadFilter(); high.type = 'highpass'; high.frequency.value = 170;
		low = ctx.createBiquadFilter(); low.type = 'lowpass'; low.frequency.value = 8000;
		const pre = ctx.createGain(); pre.gain.value = 2;
		const lim = ctx.createDynamicsCompressor();
		lim.threshold.value = -3; lim.knee.value = 0; lim.ratio.value = 20;
		lim.attack.value = 0.003; lim.release.value = 0.1;
		vol = ctx.createGain(); vol.gain.value = 0;
		// Mono aus dem linken Kanal: Radio Maisha sendet gegenphasig, gemischt bliebe fast nichts übrig
		const left = ctx.createChannelSplitter(2);
		src.connect(left);
		left.connect(high, 0);
		high.connect(low).connect(pre).connect(lim).connect(vol).connect(ctx.destination);
		r.ctx = ctx; r.out = vol;
	}
	// Browser geben Ton erst nach einer Eingabe frei. Das hier verbindet sich mit keinem Sender.
	const EVENTS = ['keydown', 'pointerdown', 'touchend'];
	function unlock() {
		graph();
		ctx.resume();
		if (!url) {
			a.src = 'data:audio/wav;base64,UklGRiYAAABXQVZFZm10IBAAAAABAAEAQB8AAIA+AAACABAAZGF0YQIAAAAAAA==';
			a.play().catch(() => {});
		}
		EVENTS.forEach((e) => window.removeEventListener(e, unlock, true));
	}
	EVENTS.forEach((e) => window.addEventListener(e, unlock, true));
	function open() {
		r.state = 1; r.error = '';
		a.src = url;
		a.play().catch((e) => {
			if (e.name === 'NotAllowedError') fail('Browser blockiert den Ton');
		});
	}
	a.addEventListener('playing', () => { if (url) r.state = 2; });
	a.addEventListener('waiting', () => { if (url && r.state === 2) r.state = 1; });
	a.addEventListener('ended', () => fail('Verbindung beendet'));
	a.addEventListener('error', () => fail('Sender nicht erreichbar'));
	r.play = (u) => { url = u; graph(); ctx.resume(); open(); };
	r.stop = () => { url = ''; r.state = 0; a.pause(); a.removeAttribute('src'); a.load(); };
	r.sound = (gain, cutoff) => {
		if (!ctx) return;
		vol.gain.setTargetAtTime(gain, ctx.currentTime, 0.05);
		low.frequency.setTargetAtTime(cutoff, ctx.currentTime, 0.05);
	};
	// Im Hintergrund steht das Spiel still, also schweigt auch das Radio; danach geht es live weiter
	document.addEventListener('visibilitychange', () => {
		if (!url) return;
		if (document.hidden) { a.pause(); r.state = 1; } else open();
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
