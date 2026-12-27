class_name JournalView
extends Control
## Tagebuch: links alle Aufträge mit Status, rechts die Einzelheiten.

signal closed

const STATES := {
	"active": ["Läuft", Color(0.80, 0.36, 0.16)],
	"open": ["Offen", Color(0.24, 0.40, 0.58)],
	"done": ["Erledigt", Color(0.25, 0.48, 0.24)],
	"late": ["Verspätet erledigt", Color(0.62, 0.45, 0.10)],
	"aborted": ["Abgebrochen", Color(0.62, 0.18, 0.12)],
}
const LEFT := 470.0
const RIGHT := 590.0
const HEIGHT := 590.0

var rows: Array[Button] = []
var take: Button               ## Annehmen-Knopf der offenen Seite
var drop: Button               ## Abbrechen-Knopf eines laufenden Auftrags
var _page: VBoxContainer
var _scroll: ScrollContainer


func setup() -> void:
	var v := UiKit.window(self, 1120.0, 0.55)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UiKit.label("Tagebuch", 34, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var sum := UiKit.label("Tag %d     %d erledigt     %d Sterne     Ansehen %d     %d Münzen" % [Game.day, Game.done_count, Stars.total(), Game.rep, Game.money], 18)
	sum.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(sum)
	if Game.touch:
		head.add_theme_constant_override("separation", 24)
		head.add_child(UiKit.button("Schließen", func() -> void: closed.emit()))
	var book := HBoxContainer.new()
	book.add_theme_constant_override("separation", 16)
	v.add_child(book)
	var list := _pane(book, LEFT)
	var fold := ColorRect.new()
	fold.color = Color(UiKit.INK, 0.22)
	fold.custom_minimum_size.x = 2
	book.add_child(fold)
	_page = _pane(book, RIGHT)
	_page.add_theme_constant_override("separation", 9)
	_scroll = _page.get_parent() as ScrollContainer
	_fill(list)
	if not Game.touch:
		v.add_child(UiKit.label("Hoch / runter: Auftrag wählen     %s Öffnen und annehmen     %s Schließen" % (["[A]", "[B]"] if Game.using_pad else ["[Enter]", Game.glyph("journal")]), 15, Color(UiKit.INK, 0.65)))
	if not rows.is_empty():
		rows[0].grab_focus()


func _pane(p: Node, w: float) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = Vector2(w, minf(HEIGHT, get_viewport_rect().size.y - 175.0) if Game.touch else HEIGHT)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	p.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	s.add_child(v)
	return v


func _fill(list: VBoxContainer) -> void:
	var qm := Game.quests
	var hurt := Game.truck.damage.list()
	if not hurt.is_empty():
		list.add_child(UiKit.label("%s, Zustand %d %%. Beschädigt: %s" % [Game.truck.spec.short, int(Game.truck.condition), ", ".join(hurt)], 16))
	list.add_child(UiKit.label("Laufende Aufträge" if qm.running.size() > 1 else "Laufender Auftrag", 19))
	if qm.active != null:
		_row(list, _from_quest(qm.active, "active"))
		for q in qm.running:
			if q != qm.active:
				_row(list, _from_quest(q, "active"))
	else:
		list.add_child(UiKit.label("Gerade keiner. Such dir unten einen aus.", 16, Color(UiKit.INK, 0.65)))
	if qm.intro() >= 3:
		var c := qm.campaign
		list.add_child(UiKit.label("Aufbau" if c.finished() else "Aufbau, Kapitel %d: %s" % [c.chapter(), Campaign.TITLES[c.chapter()]], 19))
		_build_row(list)
		for q in qm.main_offers():
			_row(list, _from_quest(q, "open"))
	list.add_child(UiKit.label("Offen an bekannten Orten", 19))
	var here := Game.truck.global_position
	var ids := Game.visited.duplicate()
	ids.sort_custom(func(a: int, b: int) -> bool: return WorldGen.flat_dist(Game.world.places[a].pos, here) < WorldGen.flat_dist(Game.world.places[b].pos, here))
	var n := 0
	for id: int in ids:
		for q in qm.offers_for(Game.world.places[id]):
			if q.kind == "main":
				continue             # steht schon unter Aufbau
			_row(list, _from_quest(q, "open"))
			n += 1
	if n == 0:
		list.add_child(UiKit.label("Besuche einen Ort, um seine Aufträge zu kennen.", 16, Color(UiKit.INK, 0.65)))
	var pr := qm.project()
	if qm.intro() >= 3 and not pr.is_empty() and int(pr.id) in Game.visited:
		list.add_child(UiKit.label("Dorfprojekt: Brunnen für %s" % pr.name, 19))
		list.add_child(UiKit.label("Baustufe %d von %d. Es fehlt: %s." % [pr.stage, WindPump.STAGES, ["Ziegel", "Wasser für den Mörtel", "Holz für den Turm", "%d Münzen für Pumpe und Windrad (im Dorf spenden)" % WindPump.COST][pr.stage]], 16, Color(UiKit.INK, 0.65)))
	list.add_child(UiKit.label("Vergangene Aufträge", 19))
	if Game.journal.is_empty():
		list.add_child(UiKit.label("Noch keine Einträge.", 16, Color(UiKit.INK, 0.65)))
	for i in range(Game.journal.size() - 1, -1, -1):
		_row(list, Game.journal[i])


func _from_quest(q: Quest, st: String) -> Dictionary:
	return {"state": st, "kind": q.kind, "title": q.title, "text": q.text, "place": Game.world.places[q.place].name, "reward": q.reward if st == "active" else Game.quests.pay_of(q), "q": q}


func _row(list: VBoxContainer, e: Dictionary) -> void:
	var b := UiKit.button("", func() -> void: pass)
	b.pressed.connect(func() -> void:
		_show(e)
		if take != null:
			# Sonst springt das Steuerkreuz zu einem anderen Eintrag links
			UiKit.stay(take, null, drop)
			take.focus_neighbor_left = take.get_path_to(b)
			if drop != null and drop != take:
				UiKit.stay(drop, take)
				drop.focus_neighbor_left = drop.get_path_to(b)
			take.grab_focus())
	b.custom_minimum_size = Vector2(LEFT - 14.0, 54.0 * Game.text_scale)
	b.focus_entered.connect(_show.bind(e))
	b.set_meta("entry", e)
	var st: Array = STATES[e.state]
	b.draw.connect(func() -> void:
		var f := ThemeDB.fallback_font
		mark(b, Vector2(26, 27.0 * Game.text_scale), 10.0, e.state)
		b.draw_string(f, Vector2(48, 23.0 * Game.text_scale), e.title, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 58, UiKit.fit(e.title, UiKit.fs(17), b.size.x - 58), UiKit.INK)
		var sub := "%s,  %s,  %s" % [st[0], QuestFactory.LABELS[e.kind], e.place]
		b.draw_string(f, Vector2(48, 43.0 * Game.text_scale), sub, HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 58, UiKit.fit(sub, UiKit.fs(14), b.size.x - 58), st[1]))
	list.add_child(b)
	rows.append(b)


## Übersicht der Hauptgeschichte
func _build_row(list: VBoxContainer) -> void:
	var c := Game.quests.campaign
	var b := UiKit.button("", func() -> void: _show_build())
	b.custom_minimum_size = Vector2(LEFT - 14.0, 54.0 * Game.text_scale)
	b.focus_entered.connect(_show_build)
	b.set_meta("entry", {"state": "active", "title": "Aufbau"})
	b.draw.connect(func() -> void:
		var f := ThemeDB.fallback_font
		mark(b, Vector2(26, 27.0 * Game.text_scale), 10.0, "done" if c.finished() else "active")
		b.draw_string(f, Vector2(48, 23.0 * Game.text_scale), "Alle Baustellen", HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 58, UiKit.fs(17), UiKit.INK)
		var part := 0.0
		for p in c.projects:
			part += float(c.stage(p)) / float(p.steps)
		var r := Rect2(48, 33.0 * Game.text_scale, b.size.x - 200, 9.0 * Game.text_scale)
		b.draw_rect(r, Color(UiKit.INK, 0.18))
		b.draw_rect(Rect2(r.position, Vector2(r.size.x * part / maxf(c.projects.size(), 1.0), r.size.y)), STATES.done[1])
		b.draw_string(f, Vector2(b.size.x - 142, 43.0 * Game.text_scale), "%d von %d fertig" % [c.built().size(), c.projects.size()], HORIZONTAL_ALIGNMENT_LEFT, 132, UiKit.fit("%d von %d fertig" % [c.built().size(), c.projects.size()], UiKit.fs(14), 132), STATES.done[1]))
	list.add_child(b)
	rows.append(b)


func _show_build() -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	take = null
	drop = null
	_scroll.scroll_vertical = 0
	var c := Game.quests.campaign
	var n := c.chapter()
	_page.add_child(UiKit.label("Alles gebaut" if c.finished() else "Kapitel %d: %s" % [n, Campaign.TITLES[n]], 26, UiKit.ACCENT))
	_page.add_child(UiKit.label("Die ganze Gegend dankt dir." if c.finished() else Campaign.INTRO[n], 18))
	var on := c.open()
	for i in range(1, n + 1):
		if i < n and c.projects.all(func(p: Dictionary) -> bool: return int(p.chapter) != i):
			continue
		if n > 1:
			_page.add_child(UiKit.label("Kapitel %d: %s" % [i, Campaign.TITLES[i]], 20))
		for p in c.projects:
			if int(p.chapter) != i:
				continue
			var d := c.done(p)
			_task("%s%s" % [p.name, "" if d else "  (%d von %d)" % [c.stage(p), p.steps]], "done" if d else "active" if p in on else "open")
			var running := Game.quests.running.any(func(q: Quest) -> bool: return QuestManager.site_of(q) == p.id)
			var l := UiKit.label("Du bist gerade dafür unterwegs." if running else c.state(p) if d or p in on else "Kommt dran, sobald eine andere Baustelle fertig ist.", 15, Color(UiKit.INK, 0.72))
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_left", 34)
			m.add_child(l)
			_page.add_child(m)
	if not c.finished():
		_page.add_child(UiKit.label("Nach jedem Bauschritt haben die Leute erst einmal zu tun. Jeder andere Auftrag bringt alle Baustellen voran, nur die Fahrschule zählt nicht.", 16, Color(UiKit.INK, 0.72)))


## Statuszeichen: Pfeil, Kreis, Haken oder Kreuz
static func mark(ci: CanvasItem, c: Vector2, r: float, st: String) -> void:
	var col: Color = STATES[st][1]
	if st == "open":
		ci.draw_arc(c, r - 1.0, 0, TAU, 32, col, 2.4, true)
		return
	ci.draw_circle(c, r, col, true, -1.0, true)
	var k := r * 0.45
	match st:
		"active":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.7, -k), c + Vector2(k * 1.1, 0), c + Vector2(-k * 0.7, k)]), UiKit.PAPER)
		"aborted":
			ci.draw_line(c + Vector2(-k, -k), c + Vector2(k, k), UiKit.PAPER, 2.4, true)
			ci.draw_line(c + Vector2(k, -k), c + Vector2(-k, k), UiKit.PAPER, 2.4, true)
		_:
			ci.draw_polyline(PackedVector2Array([c + Vector2(-k * 1.1, 0), c + Vector2(-k * 0.2, k * 0.9), c + Vector2(k * 1.2, -k * 0.9)]), UiKit.PAPER, 2.4, true)


func _show(e: Dictionary) -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	take = null
	drop = null
	_scroll.scroll_vertical = 0
	var st: Array = STATES[e.state]
	_page.add_child(UiKit.label(e.title, 26, UiKit.ACCENT))
	_page.add_child(UiKit.label(("%s, in der Nähe von: %s" if e.kind == "way" else "%s   Auftrag aus: %s") % [QuestFactory.LABELS[e.kind], e.place], 16, Color(UiKit.INK, 0.7)))
	_page.add_child(UiKit.label("Status: %s" % st[0], 20, st[1]))
	_page.add_child(UiKit.label(e.text, 18))
	if e.has("q"):
		_live(e.q as Quest, e.state == "active")
	else:
		_past(e)


func _live(q: Quest, running: bool) -> void:
	if not q.bonus.is_empty():
		_page.add_child(UiKit.label("Schwierigkeit: %s" % Stars.LEVELS[q.level], 18))
		_star(running and not Stars.still(q), "Bonusstern: " + Stars.text(q))
	_page.add_child(UiKit.label("Aufgaben", 20))
	for i in q.steps.size():
		_task(Game.quests.step_text(q) if running and i == q.idx else Quest.say(q.steps[i].text), "done" if running and i < q.idx else ("active" if running and i == q.idx else "open"))
	if running:
		var p := Game.quests.target_pos(q)
		if p != Vector3.INF:
			var far := UiKit.dist(Game.quests.goal_dist(q))
			_page.add_child(UiKit.label("Du bist im Suchgebiet" if Game.quests.inside(q) else ("Entfernung zum Suchgebiet: %s" if Game.quests.area_of(q) > 0.0 else "Entfernung zum Ziel: %s") % far, 18))
		if q.late:
			_page.add_child(UiKit.label("Die Zeit ist abgelaufen, Hilfe wird aber noch gebraucht.", 18, STATES.aborted[1]))
		elif q.time_left >= 0.0:
			_page.add_child(UiKit.label("Zeit übrig: %d:%02d" % [int(q.time_left) / 60, int(q.time_left) % 60], 18))
		if not q.cargo.is_empty():
			_page.add_child(UiKit.label("An Bord: %s (%d %%)" % [q.cargo.name, int(float(q.cargo.q) * 100.0)], 18))
	else:
		var pl: Dictionary = Game.world.places[q.place]
		_page.add_child(UiKit.label("Auftraggeber: %s, %s entfernt" % [pl.name, UiKit.dist(WorldGen.flat_dist(pl.pos, Game.truck.global_position))], 18))
	_page.add_child(UiKit.label("Ein kleiner Dank, Ansehen +%d" % q.rep if q.kind == "way" else "Lohn: bis %d Münzen, Ansehen +%d" % [q.reward if running else Game.quests.pay_of(q), q.rep], 18))
	if running:
		if q.combo:
			_page.add_child(UiKit.label("Kombiniert gefahren: %d %% Zuschlag" % (roundi(Game.quests.combo() * 100.0) - 100), 18, STATES.done[1]))
		if q != Game.quests.active:
			take = UiKit.button("Dieses Ziel zuerst anfahren", func() -> void:
				Game.quests.pin(q)
				closed.emit())
			_page.add_child(take)
		_drop_button(q)
		return
	var out := Game.quests.clashes(q)
	var text := "Auftrag annehmen"
	var no := Garage.cant(Game.truck.kind, q)
	if no != "":
		_page.add_child(UiKit.label(no + ".", 18, STATES.aborted[1]))
		return
	if not out.is_empty():
		_page.add_child(UiKit.label(Game.quests.why_not(q) + ".", 18, STATES.aborted[1]))
		text = "Stattdessen annehmen und abbrechen: %s (Ansehen -%d)" % [", ".join(out.map(func(o: Quest) -> String: return o.title)), out.filter(func(o: Quest) -> bool: return o.extra != "way").size() * 2]
	elif not Game.quests.jobs().is_empty():
		text = "Dazu annehmen (alle zusammen: %d %% mehr Lohn)" % (roundi(Game.quests.combo() * 100.0) - 100)
	take = UiKit.button(text, _take.bind(q))
	take.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(take)


## Abbrechen fragt einmal nach, ein Druck aus Versehen kostet nichts
func _drop_button(q: Quest) -> void:
	var b := UiKit.button("Auftrag abbrechen", func() -> void: pass)
	b.pressed.connect(func() -> void:
		if b.has_meta("sure"):
			Game.quests.abandon(q)
			closed.emit()
		else:
			b.set_meta("sure", true)
			b.text = "Wirklich abbrechen?" if q.extra == "way" else "Wirklich abbrechen? (Ansehen -2)")
	_page.add_child(b)
	drop = b
	if take == null:
		take = b


func _take(q: Quest) -> void:
	for o in Game.quests.clashes(q):
		Game.quests.abandon(o)
	Game.quests.start(q)
	closed.emit()


func _past(e: Dictionary) -> void:
	_page.add_child(UiKit.label("Aufgaben", 20))
	var tasks: Array = e.tasks
	for i in tasks.size():
		_task(tasks[i], "done" if e.state != "aborted" or i < int(e.idx) else "aborted")
	_page.add_child(UiKit.label("Tag %d, %02d:%02d Uhr" % [e.day, int(e.clock), int(fmod(float(e.clock), 1.0) * 60.0)], 18))
	if e.state == "aborted":
		if e.kind != "way":
			_page.add_child(UiKit.label("Ansehen -2", 18))
	else:
		if e.kind != "way":
			_page.add_child(UiKit.label("Lohn: %d von %d Münzen" % [e.pay, e.reward], 18))
		if float(e.quality) < 0.995:
			_page.add_child(UiKit.label("Zustand bei der Ankunft: %d %%" % int(float(e.quality) * 100.0), 18))
		for s: Array in e.get("stars", []):
			_star(not s[0], s[1])
		_page.add_child(UiKit.label("„%s“" % e.thanks, 18, UiKit.ACCENT))


func _star(lost: bool, text: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var m := Control.new()
	m.custom_minimum_size = Vector2(24, 24)
	m.draw.connect(func() -> void: UiKit.draw_star(m, Vector2(12, 14), 10.0, not lost))
	h.add_child(m)
	var l := UiKit.label(text, 18, UiKit.INK if not lost else Color(UiKit.INK, 0.55))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	_page.add_child(h)


func _task(text: String, st: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var m := Control.new()
	m.custom_minimum_size = Vector2(24, 24)
	m.draw.connect(func() -> void: mark(m, Vector2(12, 13), 8.5, st))
	h.add_child(m)
	var l := UiKit.label(text, 18, UiKit.INK if st == "active" else Color(UiKit.INK, 0.72))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	_page.add_child(h)


func _process(dt: float) -> void:
	var a := Input.get_axis("cam_up", "cam_down")
	if absf(a) > 0.2:
		_scroll.scroll_vertical += int(a * dt * 700.0)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("journal") or e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		closed.emit()
