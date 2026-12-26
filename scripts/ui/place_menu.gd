class_name PlaceMenu
extends Control
## Fenster an jedem Ort: Aufträge, Tanken, Reparatur, Verbesserungen.

signal closed
signal rest(hour: float)      ## bis zu dieser Stunde warten

var place: Dictionary
var cols: HBoxContainer       ## links die Aufträge, rechts alles Weitere
var go: Button                ## Weiterfahren
var _v: VBoxContainer


func setup(p: Dictionary) -> void:
	place = p
	_v = UiKit.window(self, 780.0)
	_fill()


func _fill() -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	var t := Game.truck
	go = UiKit.button("Weiterfahren", func() -> void: closed.emit())
	var title := UiKit.label("%s" % place.name, 32, UiKit.ACCENT)
	if Game.touch:
		# Oben ist der Knopf ohne Wischen erreichbar
		var head := HBoxContainer.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		head.add_child(go)
		_v.add_child(head)
	else:
		_v.add_child(title)
	_v.add_child(UiKit.label("%d Münzen   Ansehen %d   %d Sterne" % [Game.money, Game.rep, Stars.total()], 18))
	cols = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	_v.add_child(cols)
	var left := _column(cols, 540.0)
	var right := _column(cols, 440.0)
	left.add_child(UiKit.label("Schwarzes Brett", 22))
	var qm := Game.quests
	for q in qm.tasks_at(place):
		_wide(left, "%s\n%s" % [q.step().prompt, q.title], _task.bind(q), 540.0)
	if not qm.running.is_empty():
		left.add_child(UiKit.label(_aboard(), 16, UiKit.GREEN))
	for q in qm.offers_for(place):
		var no := qm.why_not(q)
		var head := "Gleiches Ziel, " if q.extra == "mate" else ""
		if q.kind == "main":
			head = "Kapitel %d, " % qm.campaign.chapter()
		var pay := int(qm.pay_of(q) * (qm.combo() if no == "" and not qm.jobs().is_empty() else 1.0))
		var ob := _wide(left, "%s%s, %s: %s\n%s\n%s%s" % [head, QuestFactory.LABELS[q.kind], Stars.LEVELS[q.level], q.title, q.text, "Bonusstern: %s\n" % Stars.text(q) if no == "" and not q.bonus.is_empty() else "", ("Lohn bis %d Münzen" % pay if no == "" else no + ".") + _ideal(q)], _take.bind(q), 540.0)
		ob.disabled = no != ""
	_works(left)
	_well(left)
	var garage: bool = place.kind == "garage"
	if garage or Game.cars.size() > 1:
		right.add_child(UiKit.label("Fahrzeug: %s" % t.spec.name, 22))
		_wide(right, "Fahrzeuge kaufen und wechseln" if garage else "Fahrzeug wechseln", _cars)
	if garage:
		var open := Game.UPGRADES.size() - Game.upgrades.size()
		_wide(right, "Umbauten: %s" % ("alle eingebaut" if open == 0 else "noch %d zu haben" % open), _parts)
	right.add_child(UiKit.label("Versorgung", 22))
	var pumps: bool = garage or place.kind == "fuel"
	var cafe := qm.campaign.perk("rest", int(place.id))
	var half := qm.campaign.perk("shed")
	var price := (1.0 if pumps else 1.5) * (0.7 if cafe else 1.0)
	var liters := minf(t.tank_size() - t.fuel, Game.money / price)
	var full := t.tank_size() - t.fuel < 1.0
	var fb := _wide(right, "Tank ist voll" if full else "Tanken: %d l für %d Münzen" % [int(liters), int(ceilf(liters * price))], _fuel.bind(liters, price))
	fb.disabled = liters < 1.0
	if cafe:
		right.add_child(UiKit.label("Die Raststätte läuft: Diesel kostet hier 30 % weniger.", 15, UiKit.GREEN))
	if not pumps:
		right.add_child(UiKit.label("Diesel aus dem Kanister. An Zapfsäulen ist er ein Drittel billiger.", 15))
	if Game.money < 10 and t.fuel < 12.0:
		_wide(right, "Um einen Kanister bitten (15 l geschenkt)", _gift)
	if garage or place.kind == "ranger":
		var broken := t.damage.list()
		var need := 100.0 - t.condition
		if not broken.is_empty():
			need = maxf(need, 1.0)      # auch eine kleine Schramme lässt sich ausbessern
		var rate := (1.2 if garage else 1.8) * (0.5 if half else 1.0)
		var amt := minf(need, Game.money / rate)
		var rb := _wide(right, "Auto ist in Ordnung" if need < 1.0 else "Reparieren: +%d %% für %d Münzen" % [int(amt), int(ceilf(amt * rate))], _repair.bind(amt, rate))
		rb.disabled = amt < 1.0
		if not broken.is_empty():
			right.add_child(UiKit.label("Beschädigt: %s" % ", ".join(broken), 15))
		if half:
			right.add_child(UiKit.label("Dank der Prüfhalle zum halben Preis.", 15, UiKit.GREEN))
	var dark := DayCycle.is_dark()
	var hurry := Game.quests.running.any(func(q: Quest) -> bool: return q.time_left > 0.0)
	right.add_child(UiKit.label("Rasten", 22))
	var to := DayCycle.MORNING if dark else DayCycle.EVENING
	var wb := _wide(right, "Ein eiliger Auftrag läuft, keine Zeit zum Rasten" if hurry else "Bis zum Morgen warten (7 Uhr)" if dark else "Bis zur Nacht warten (20 Uhr)", func() -> void: rest.emit(to))
	wb.disabled = hurry
	if garage:
		right.add_child(UiKit.label("Fahrschule", 22))
		_wide(right, "Üben: 4L, Sperren und Winde", _school)
	if not Game.touch:
		_v.add_child(go)
	# Weiterfahren steht unter beiden Spalten, beim Tippen darüber
	for c: Node in [left, right]:
		UiKit.chain(c, go if Game.touch else null, null if Game.touch else go)
	var ends := (left if left.get_children().any(func(c: Node) -> bool: return c is Button) else right).get_children().filter(func(c: Node) -> bool: return c is Button)
	UiKit.stay(go, null if Game.touch else ends[-1], ends[0] if Game.touch else null)
	if place.kind == "fuel" and Game.quests.task_at(place) == "" and not fb.disabled:
		fb.grab_focus()
	elif not UiKit.focus_first(left):
		go.grab_focus()


func _cars() -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	_v.add_child(UiKit.label("Fahrzeuge", 32, UiKit.ACCENT))
	var purse := UiKit.label("", 18)
	var count := func() -> void: purse.text = "%d Münzen   Ansehen %d   Wechseln kostet nichts, in jedem Ort" % [Game.money, Game.rep]
	count.call()
	_v.add_child(purse)
	var page := CarPage.new()
	_v.add_child(page)
	page.setup(place.kind == "garage")
	page.changed.connect(count)
	page.back.connect(_fill)


## Umbauten gelten für alle Fahrzeuge, an denen es das Teil gibt
func _parts() -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	_v.add_child(UiKit.label("Umbauten", 32, UiKit.ACCENT))
	_v.add_child(UiKit.label("%d Münzen   Ansehen %d   Gelten für alle Fahrzeuge, an denen es das Teil gibt" % [Game.money, Game.rep], 18))
	for k: String in Game.UPGRADES:
		var u: Dictionary = Game.UPGRADES[k]
		var own := Game.has_upgrade(k)
		var b := _wide(_v, "%s, %s\n%s" % [u.name, "eingebaut" if own else "%d Münzen, ab Ansehen %d" % [u.cost, u.rep], u.text], _buy.bind(k), 700.0)
		b.disabled = own or Game.money < int(u.cost) or Game.rep < int(u.rep)
	_v.add_child(UiKit.button("Zurück", _fill))
	UiKit.focus_first(_v)


## Übungen fürs Gelände, beliebig oft
func _school() -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	_v.add_child(UiKit.label("Fahrschule", 32, UiKit.ACCENT))
	_v.add_child(UiKit.label("Vier kurze Übungen an echten Stellen in der Nähe. Freiwillig und beliebig oft, bezahlt wird das erste Mal.", 17))
	var qm := Game.quests
	var done: Dictionary = qm.salts.get("school", {})
	for i in QuestFactory.LESSONS.size():
		var q := qm.factory.make("school", place, i)
		if q == null:
			continue
		var no := qm.why_not(q)
		if no != "" and qm.used().has("hitch"):
			no = "Mit Anhänger oder während eines Geländeauftrags geht das nicht"
		var b := _wide(_v, "%s%s\n%s" % [QuestFactory.LESSONS[i][0], "  (geschafft)" if done.has(q.title) else "", q.text if no == "" else no + "."], _take.bind(q), 700.0)
		b.disabled = no != ""
	_v.add_child(UiKit.button("Zurück", _fill))
	UiKit.focus_first(_v)


## Stand der Hauptgeschichte an diesem Ort
func _works(left: VBoxContainer) -> void:
	var qm := Game.quests
	var p := qm.campaign.at_place(int(place.id))
	if p.is_empty() or qm.intro() < 3:
		return
	var c := qm.campaign
	if c.done(p):
		left.add_child(UiKit.label("%s steht. %s." % [Campaign.KINDS[p.kind].name, Campaign.KINDS[p.kind].perk], 16, UiKit.GREEN))
	elif p in c.open() and not (c.wait(p) <= 0 and qm.main_offers().any(func(q: Quest) -> bool: return QuestManager.site_of(q) == p.id)):
		left.add_child(UiKit.label("Baustelle %s: Schritt %d von %d. %s" % [Campaign.KINDS[p.kind].name, c.stage(p), p.steps, c.state(p) if c.wait(p) > 0 else "Du bist gerade dafür unterwegs."], 16))


## Stand des Dorfprojekts
func _well(left: VBoxContainer) -> void:
	var pr := Game.quests.project()
	if Game.quests.has_well(place.id):
		left.add_child(UiKit.label("Der neue Brunnen läuft. Aufträge von hier bringen 10 % mehr Lohn.", 16))
	elif pr.get("id", -1) == int(place.id) and Game.quests.intro() >= 3:
		left.add_child(UiKit.label("Dorfprojekt: Brunnen mit Windrad", 22))
		if pr.stage < 3:
			left.add_child(UiKit.label("%s. Noch zu holen: %s, dann Pumpe und Windrad für %d Münzen." % [["Abgesteckt", "Ziegel sind da", "Fertig gemauert"][pr.stage], ", ".join(["Ziegel", "Wasser für Mörtel", "Holz für den Turm"].slice(pr.stage)), WindPump.COST], 16))
		else:
			var b := _wide(left, "%d Münzen für Pumpe und Windrad spenden" % WindPump.COST, func() -> void:
				Game.quests.donate()
				closed.emit(), 540.0)
			b.disabled = Game.money < WindPump.COST


func _column(p: Node, w: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = w
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	return v


func _wide(p: Node, text: String, f: Callable, w := 440.0) -> Button:
	var b := UiKit.button(text, f)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = w
	b.add_theme_font_size_override("font_size", UiKit.fs(17))
	p.add_child(b)
	return b


## Was schon mitfährt und was noch frei ist
func _aboard() -> String:
	var full := Game.quests.used()
	var free: Array[String] = []
	for k: Array in [["seat", "Sitze"], ["bed", "Ladefläche"], ["hitch", "Anhängerkupplung"]]:
		if not full.has(k[0]):
			free.append(k[1])
	var on := Game.quests.running.map(func(q: Quest) -> String: return q.title)
	return "Unterwegs: %s.\n%s" % [", ".join(on), "Noch frei: %s. Zusammen bringt jeder Auftrag %d %% mehr." % [", ".join(free), roundi(Game.quests.combo() * 100.0) - 100] if not free.is_empty() and Game.quests.running.size() < QuestManager.MAX_RUN else "Mehr passt nicht hinein."]


## Das geeignete Fahrzeug, sobald man die Wahl kennt
func _ideal(q: Quest) -> String:
	if Garage.fits_best(Game.truck.kind, q) and Garage.cant(Game.truck.kind, q) == "":
		return "  %s: 25 %% mehr" % Game.truck.spec.short
	var l := Garage.ideal(q).map(func(k: String) -> String: return Garage.spec(k).short)
	return "" if l.is_empty() else "  Ideal: %s, 25 %% mehr" % " oder ".join(l)


func _task(q: Quest) -> void:
	if Game.quests.do_task(q):
		if Game.quests.boarding() or Game.quests.tasks_at(place).is_empty():
			closed.emit()
		else:
			_fill()


func _take(q: Quest) -> void:
	Game.quests.start(q)
	closed.emit()


func _fuel(l: float, price: float) -> void:
	Game.money = maxi(Game.money - int(ceilf(l * price)), 0)
	Game.truck.fuel += l
	_fill()


func _gift() -> void:
	Game.truck.fuel += 15.0
	_fill()


func _repair(a: float, rate: float) -> void:
	Game.money = maxi(Game.money - int(ceilf(a * rate)), 0)
	Game.truck.mend(a)
	_fill()


func _buy(k: String) -> void:
	var u: Dictionary = Game.UPGRADES[k]
	Game.money -= int(u.cost)
	Game.upgrades.append(k)
	if k == "rack":
		Game.truck.fit_rack()
	Game.sfx("success")
	_parts()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
