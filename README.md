# Heart of Africa

**Im Browser spielen: https://joergsf4.github.io/Savanne/**

Auf einem Rechner am besten mit Chrome, Edge oder Firefox, mit Tastatur oder Gamepad (einmal eine Taste drücken, damit der Browser es erkennt). Der erste Aufruf lädt rund 10 MB. Der Spielstand bleibt im Browser. Gegenüber der Desktop-Version fehlen einige Lichteffekte, und das Autoradio zeigt keine Liedtitel. Die Seite ist für Suchmaschinen gesperrt (`noindex`, steht in `export_presets.cfg`).

**Herunterladen für Mac und Windows: https://github.com/joergsf4/Savanne/releases/latest**

- Mac (Apple und Intel, ab macOS 11): Zip öffnen, „Heart of Africa“ in den Ordner Programme ziehen und starten. Die App ist nicht bei Apple registriert, deshalb blockiert macOS den ersten Start. Dann unter Systemeinstellungen, Datenschutz & Sicherheit, ganz unten „Dennoch öffnen“ wählen.
- Windows (64 Bit, ab Windows 10): Zip entpacken und `HeartOfAfrica.exe` starten. Meldet sich SmartScreen, auf „Weitere Informationen“ und „Trotzdem ausführen“ klicken.

Der Spielstand liegt auf dem Rechner und ist vom Browser getrennt. Gebaut werden beide mit `tools/nativ.sh` (Ergebnis in `out/nativ`), die Browser-Version mit `tools/web.sh`.

Low-Poly-Spiel für Godot 4.7: Mit dem Geländewagen durch eine prozedural erzeugte afrikanische Savanne fahren, liefern, bergen und helfen.

## Starten

```sh
godot --path .
```

Oder das Projekt im Godot-Editor öffnen und F5 drücken.

## iPhone und iPad

Dieselbe Adresse in Safari öffnen und das Gerät quer halten. Links liegen Lenkrad und Hupe, rechts Gas und Bremse (weiter oben gedrückt heißt kräftiger), oben Pause, Karte und „Auto“; dahinter klappen Antrieb, Sperren, Licht, Kamera, Radio und Tagebuch auf. Licht, Antrieb, Sperren und Winde erscheinen von selbst über den Pedalen, wenn sie gerade helfen. Unten stehen Tempo, Gang und Tank, der Zustand nur nach Schäden; Uhrzeit, Münzen und alles Weitere zeigt die Pause. Was gerade zu tun ist, steht auf einer Tafel in der Mitte, die man antippt. Wischen auf der freien Fläche dreht die Kamera. Vollbild gibt es über Teilen, „Zum Home-Bildschirm“; diese App hat einen eigenen Spielstand. Ein verbundenes Gamepad blendet die Knöpfe aus.

Die Finger bedient `scripts/ui/touch_pad.gd`, die Schriftgröße richtet `Game.fit()` nach dem Bildschirm. `scripts/core/quality.gd` hält auf solchen Geräten die Bildrate, indem es die Auflösung der 3D-Ansicht anpasst. Test: `tests/run.sh touch`, mit Bildern über `-- touch <Ordner> [BreitexHöhe]` (nicht headless).

## Vorführung

Wer den Titel ein paar Sekunden in Ruhe lässt, bekommt die Savanne vorgeführt: Der Wagen fährt von selbst durch elf Szenen vom Morgen bis in die Nacht, etwa neben rennenden Zebras, vorbei an Elefanten im Sonnenuntergang oder zum Dorffeuer. „Savanne anschauen“ im Hauptmenü startet sie sofort. Jede Taste holt das Menü zurück. Gespeichert wird dabei nichts. Szenen, Uhrzeiten und Dauer stehen oben in `scripts/core/attract.gd`.

## Himmel

Die Haufenwolken sind echte Volumen: `shaders/cloud_bake.gdshader` tastet eine 3D-Dichte ab und schreibt das Ergebnis streifenweise in eine Himmelskarte (etwa eine Sekunde je Karte), `scripts/world/clouds.gd` blendet weich von Karte zu Karte. Himmel, Wasserspiegelung und Sterne lesen dieselbe Karte. Nachts lösen sich die Wolken weitgehend auf. Der Sternenhimmel (`scripts/world/night_sky.gd`) zeigt die hellsten echten Sterne an ihrem Platz, etwa das Kreuz des Südens, Skorpion und Orion, dazu rund 9000 erfundene schwache, die Milchstraße, die Magellanschen Wolken und ab und zu eine Sternschnuppe. Er dreht sich einmal am Tag wie knapp südlich des Äquators. Probebilder ohne Welt: `-- himmel <Ordner>` (nicht headless).

## Spielen

- An jedem Ort steht ein Schwarzes Brett. Im Ort anhalten und **A** drücken: Aufträge, Tanken, an Werkstatt und Rangerstation auch Reparatur. Umbauten gibt es in der Werkstatt.
- Fahrzeuge: In der Werkstatt lassen sich fünf weitere kaufen, gewechselt wird kostenlos in jedem Ort, solange nichts an Bord ist. Keines ist rundum besser. Im passenden Fahrzeug bringt ein Auftrag 25 % mehr Lohn, am Brett steht, welches ideal ist. Was ein Fahrzeug nicht kann, ist mit Begründung gesperrt; der Geländewagen kann alles. Jedes hat eigenen Tank und Zustand, Umbauten gelten für alle.
- Schäden: Wo es kracht, bleiben Beulen und Schrammen, Scheiben und Lampen gehen zu Bruch, Stoßstange, Haube und Spiegel lösen sich und fallen irgendwann ab. Je nach Treffer leiden Motor, Kühler, Lenkung, Federung oder ein Reifen, und das merkt man beim Fahren. Liegen bleibt man nie. Unterwegs anhalten und **A** halten flickt das Nötigste umsonst, Werkstatt und Rangerstation machen alles wieder heil.
- Die ersten drei Aufträge sind zum Üben: Wasser liefern, einen Baumstamm mit der Winde wegziehen, einen Heuanhänger bringen. Danach wechselt der Aushang jeden Tag.
- Hauptgeschichte „Aufbau“: Nach den drei Übungsaufträgen meldet sich eine Ingenieurin per Funk. In jedem Ort fehlt ein besonderes Gebäude, dazu kommen zwei Brücken über den Fluss, verteilt auf vier Kapitel. Erst die Ingenieurin hinbringen, dann Baulager, Bauarbeiter und Material oder Maschinen; bei den Brücken auch vermessen, Bagger, Stahlträger und Bohlen. Nach jedem Bauschritt ruht die Baustelle, bis zwei andere Aufträge erledigt sind. Sie zählen für alle Baustellen zugleich, nur die Fahrschule zählt nicht. Höchstens drei Projekte sind gleichzeitig offen, ein Abbruch kostet keinen Baufortschritt. Den Stand zeigen Tagebuch und Karte (Kegel: Baustelle).
- Was gebaut ist, hilft überall:

| Bau | Vorteil |
|---|---|
| Prüfhalle (Werkstatt) | Reparaturen kosten die Hälfte |
| OP-Trakt (Klinik) | 25 % mehr Zeit bei Medizinaufträgen |
| Tierwaisenhaus (Rangerstation) | Tierrettung und Wildhüter zahlen 15 % mehr |
| Raststätte (Tankstellen) | Diesel dort 30 % billiger |
| Schule, Markthalle, Getreidemühle (Dörfer) | Fahrgäste, Lieferungen, Anhänger zahlen je 15 % mehr |
| Ziegelei | nur noch ein Auftrag zwischen zwei Bauschritten |
| Funkhaus | Suchgebiete um ein Drittel kleiner |
| Solarwerk | Straßenlampen, Notrufe und Vermisstensuchen zahlen 15 % mehr |
| Gemeindehaus (nur auf Karten mit sieben Dörfern) | Kombinieren bringt 25 statt 15 % mehr |
| Brücken | Abkürzung über den Fluss ohne Furt |

- Aufträge kombinieren: Bis zu drei laufen zugleich, solange der Platz reicht. Es gibt einmal Fahrgäste, einmal Ladefläche und einmal Anhänger; zwei Aufträge mit Fahrgästen gehen also nicht zusammen. Am Brett hängt oft etwas mit demselben Ziel. Wer kombiniert fährt, bekommt 15 % Zuschlag. Der Einsatz mit den Wildhütern braucht das leere Auto. **Q** (oder die Zeile im HUD antippen) wechselt das Ziel, im Tagebuch geht es auch.
- Fotosafari: Touristen zu zwei oder drei Tierplätzen fahren. Die Anzeige sagt, wie nah es sein muss und wie schnell es höchstens sein darf. Im Stand steigen die Gäste aus und fotografieren, von nahem gibt es mehr Lohn. Wer Gas gibt, ruft sie zurück. Bei Löwen bleiben alle im Wagen. Laufen die Tiere weg, sinkt die Laune der Gäste; dann abwarten und leiser wiederkommen.
- Dorfprojekt: Ein Dorf nach dem anderen baut einen Brunnen mit Windrad. Ziegel, Wasser und Holz sind Aufträge am Schwarzen Brett, Pumpe und Windrad kosten eine Spende von 250 Münzen im Ortsmenü. Der Bau wächst sichtbar mit, am Ende feiert das Dorf und zahlt künftig 10 % mehr Lohn.
- Abends wird manchmal jemand vermisst. Das Lagerfeuer leuchtet weit, bei Tag verrät es der Rauch.
- Impfrunde: eine Ärztin mit Kühlbox durch bis zu drei Dörfer fahren und zurückbringen.
- Unterwegs kommen Funksprüche mit Notfällen herein.
- Das goldene Dreieck im Kompass zeigt zum Ziel. Muss etwas in der Savanne gefunden werden (Vermisste, Pannen, Tiere, Lager, Schlammlöcher), zeigt die Karte nur ein Suchgebiet, und der Kompass führt bis an dessen Rand. Wer dort lange vergeblich sucht, bekommt ein kleineres Gebiet. Erst nach dem Fund wird die Stelle angezeigt.
- Im Tagebuch stehen die laufenden Aufträge mit ihren Schritten, offene Aufträge bekannter Orte und alles Vergangene mit Status. Offene Aufträge lassen sich dort direkt annehmen.
- Nachts ist es wirklich dunkel. Das Licht geht in der Dämmerung von selbst an, noch einmal drücken schaltet das Fernlicht dazu. Wer lieber bei Tag fährt, wartet in jedem Ort unter „Rasten“ bis zum Morgen (7 Uhr), am Tag auch bis zur Nacht (20 Uhr). Nur mit einem eiligen Auftrag geht das nicht.
- Diesel ist an den Zapfsäulen (Werkstatt und zwei Tankstellen, Symbol auf der Karte) am billigsten. Bei Reserve zeigt der Kompass den Weg dorthin.
- Fracht und Fahrgäste mögen kein Gerüttel. Wer langsam fährt, bekommt den vollen Lohn.
- Ein Zeitlimit gibt es nur bei medizinischen Aufträgen. Wer zu spät kommt, hilft trotzdem noch, verdient aber weniger.
- Anhänger: Auto mit Platz hinter dem Heck abstellen und **A** halten. Mit Anhänger früher bremsen, weit ausholen und langsam rückwärts fahren. Kippt er um, stellt das Aufrichten das ganze Gespann wieder hin.
- Wildhüter: Aufträge an der Rangerstation. Zwei Wildhüter steigen ein, das Ziel ist ein Lager (leise anfahren, Rauch beachten), eine Verfolgungsjagd (dranbleiben, bis der Fluchtwagen aufgibt, oder ihm den Weg versperren; abgeworfene Kisten zerplatzen; wer abreißen lässt, bekommt weniger Lohn) oder eine Straßensperre (rechtzeitig da sein). Bis zur Festnahme darf bei Jagd und Sperre gerast werden, ohne dass Wohlbefinden oder Fahrwerk leiden. Vor Ort in der Nähe anhalten und **A** drücken: Die Wildhüter legen den Jägern Handschellen an, führen sie zum Auto und alle fahren mit zur Station. Geschossen wird nicht.
- Ein- und Aussteigen: Wer mitfährt, geht zur Tür, steigt ein und am Ziel wieder aus, in jedem Fahrzeug auf seine Art (Schiebetür im Kleinbus, Trittstufen am Safariwagen, Helm auf dem Motorrad). So lange steht der Wagen, und Zeitaufträge halten an. Kleinbus und Safariwagen füllen sich von hinten. Noch einmal **A** überspringt es.
- Abholen und Abgeben: Ein gelber Ring mit Pfeil zeigt die Stelle. Im Ring genügt [A]; von weiter weg geht es im Ort auch über das Ortsmenü.
- Autoradio: echte Livesender aus Kenia und Tansania. Es ist bei jedem Start aus und verbindet sich erst nach dem Einschalten; dabei sieht der Sender wie bei jedem Webradio die IP-Adresse. Weit weg von Orten rauscht es. Ohne Internet läuft das Spiel normal weiter. Sender stehen in `radio.txt` (nur MP3) und lassen sich dort ergänzen; für die Browser-Version muss ein Sender außerdem HTTPS und den Zugriff fremder Seiten (CORS) erlauben. Wer das Spiel veröffentlicht, braucht vorher die Erlaubnis der Sender.
- Dörfer: Tagsüber wird Hirse gestampft, gekocht, Wasser geholt, geerntet, verkauft, gefegt und geschwatzt. Kinder spielen Fußball, Fangen und Seilspringen und kommen winkend angelaufen, wenn der Wagen langsam vorbeikommt. In manchen Orten hält ein Safaribus mit Touristen, die alles fotografieren, auch den Wagen. Ab etwa 17:40 Uhr trifft sich das Dorf am Feuer, nach 21:30 Uhr schläft es. Wer im Weg steht, springt zur Seite.
- Tiere: Löwen, Nashörner, Elefanten, Zebras, Gnus und viele mehr leben in der Steppe, Flusspferde, Krokodile und Flamingos am Wasser. Sie grasen, ruhen und heben den Kopf, wenn der Wagen kommt. Wer schnell heranfährt, jagt die ganze Herde auf; wer schleicht, kommt nah heran. Kuhreiher, Kronenkraniche, Perlhühner, Gabelracken, Geier und Flamingos fliegen auf und landen ein Stück weiter.
- Pisten queren den Fluss an flachen Furten. Tieferes Wasser bremst stark.
- Schlüsselstellen: Morast, Tiefsand und Steilhänge sind mit Warntafel und rot-weißen Pfosten markiert und stehen auf der Karte (Wellen, Punkte, Dreieck). Auf Pisten liegt keine. Im Morast helfen 4L, beide Sperren und wenig Gas, im Tiefsand 4L und die Mittelsperre, am Steilhang 4L, beide Sperren und halbes Gas; bergab bremst in 4L der Motor. Vollgas gräbt die Räder ein.
- Feststecken: Kurze Tipps nennen Ursache und nächsten Schritt (in den Optionen abschaltbar). Hilft nichts mehr, die Winde an einen Baum oder Pfosten hängen und das Auto herausziehen. Nachlesen lässt sich alles in der Pause unter „Fahrtechnik“.
- Bergen: Steckt jemand fest, entscheidet dein eigener Standplatz. Von Gras, Erde oder Piste und aus gut 20 m Abstand hält der Wagen, auf Sand oder bergauf rutscht er selbst zur Last. Dann nennt ein Hinweis den Grund, und eine andere Seite hilft.
- Aufgeben: Laufende Aufträge lassen sich im Tagebuch und in der Pause abbrechen, das kostet 2 Ansehen.
- Fahrschule: In der Werkstatt gibt es vier kurze, freiwillige Übungen: Steilhang, Sperren im Morast, Selbstbergung und Lasten ziehen.
- Geländeaufträge: Funkmast auf dem Steilhang, Messgerät aus Tiefsand oder Morast, Safaribus bergen, Vermessung an drei Stellen und die Expedition, die alles verbindet. Mittlere gibt es ab 5, schwere ab 12 Sternen, die Expedition ab 25.
- Sterne: Jeder Auftrag bringt bis zu drei, für das Erledigen, für gute Behandlung von Fracht, Gästen oder Auto und für ein freiwilliges Bonusziel (Zeit, ohne Winde, ohne Schaden und Ähnliches). Jeder Zusatzstern bringt 10 % mehr Lohn. Scheitern kann man daran nicht.
- Wendungen: Bei etwa jedem dritten Auftrag passiert unterwegs etwas: ein Baumstamm oder Rinder auf der Piste, jemand braucht Starthilfe, oder per Funk kommt ein neues Ziel gegen Aufpreis. Nichts davon ist Pflicht.
- Am Wegesrand: Selten, etwa alle fünf bis acht Kilometer, steht jemand an der Piste: ein Anhalter, eine Frau mit schwerem Wasserkrug, jemand mit einer Panne, ein Auto neben der Piste (nur mit Winde) oder ein Hirte, dem eine Ziege entlaufen ist. Kein Funkspruch kündigt es an. Wer daneben anhält, kann mit **A** helfen, wer weiterfährt, verliert nichts. Zum Dank gibt es etwas Ansehen und ein paar Münzen oder Diesel, aber keine Sterne, und für die Baustellen zählt es nicht. Bei eiligen Aufträgen und Einsätzen mit den Wildhütern bleibt der Wegesrand leer, nachts gibt es nur Pannen. Alles dazu steht in `scripts/quests/wayside.gd`.
- Hupe: Leute gehen aus dem Weg, Kinder kommen winkend angelaufen, Tiere scheuchen auf. Bei einer Fotosafari also besser nicht.
- Gegenverkehr: Etwa einmal je Auftrag kommt auf der Piste ein Kombi, ein Sammeltaxi oder ein Laster entgegen. Alle fahren rechts, weichen aus und halten an, wenn der Weg versperrt ist. Wer hupt, bekommt Antwort.
- Gespeichert wird automatisch in Orten, nach jedem Auftragsschritt und beim Beenden.

| Funktion | Gamepad | Tastatur |
|---|---|---|
| Gas / Bremse | RT / LT | W / S |
| Rückwärts | LT im Stand loslassen und erneut drücken | S ebenso |
| Lenken / Umsehen | linker / rechter Stick | A, D / I J K L |
| Interagieren | A | E |
| Handbremse | B | Leertaste |
| Winde anhängen, lösen | X | F |
| Seil einziehen / geben | RB / LB | R / V |
| Schalten (manueller Modus) | RB / LB | R / V |
| 2H, 4H, 4L | D-Pad hoch | 1 |
| Differenzialsperren | D-Pad runter | 2 |
| Automatik / manuell | D-Pad rechts | 3 |
| Licht: Abblendlicht, Fernlicht, aus | D-Pad links | H |
| Hupe | LB (bei Automatik und ohne Windenseil) | G |
| Kamera | Y | C |
| Autoradio: an, nächster Sender (halten: aus) | L3 (linker Stick) | B |
| Tagebuch | R3 (rechter Stick) | T |
| Nächstes Ziel (bei mehreren Aufträgen) | Tagebuch | Q oder Tab |
| Karte / Pause | View / Menu | M / Esc |

| Fahrzeug | Preis, ab Ansehen | Stark | Schwach |
|---|---|---|---|
| Geländewagen | von Anfang an | kann alles ordentlich | nirgends der Beste |
| Motorrad | 900, 10 | schnell, sparsam, Medizin und leichte Fracht | ein Mitfahrer oder 100 kg, keine Winde, kein Anhänger, kann umfallen |
| Safariwagen | 1400, 20 | Tiere bleiben ruhiger, sechs Gäste | hoher Schwerpunkt, 150 kg Ladung |
| Pickup | 1600, 25 | zwei Lieferungen zugleich, zieht Anhänger ruhig | nur ein Mitfahrer, unbeladen leichtes Heck |
| Kleinbus | 1800, 30 | zwei Fahrgast-Aufträge zugleich, weiche Federung | nur Heckantrieb, keine Winde, kein Anhänger |
| Bergetruck | 3000, 45 | Winde mit 6 t, große Räder für Morast und Wasser | langsam, durstig, ein Mitfahrer |

Wer ohne Winde festsitzt (Motorrad, Kleinbus), hält **A** und schiebt, mit der Bremse rückwärts. Das geht auch mit leerem Tank.

## Aufbau

| Ordner | Inhalt |
|---|---|
| `scripts/core` | Ablauf, Spielzustand, Eingabe, Speichern |
| `scripts/world` | Kartengenerator, Pistennetz, Terrain, Orte, Tageszeit |
| `scripts/vehicle` | Federung, Reifen, Antrieb, Anhänger, Winde, Kamera, Staub |
| `scripts/quests` | Aufträge: Datenmodell, Erzeugung, Ablauf |
| `scripts/actors`, `scripts/art` | Menschen, Herden, Wildtiere, Wilderer, alle Modelle als Code |
| `scripts/audio` | Klangsynthese: Motor, Untergründe, Tiere, Dorf (alles berechnet, keine Tondateien) |
| `scripts/ui` | HUD, Karte, Menüs |
| `shaders` | Boden, Pflanzen, Himmel, Wasser, Autolack |

Alle Werte der Fahrzeuge stehen in der Tabelle `scripts/vehicle/garage.gd`. Die Modelle liegen in `scripts/art/` (`truck_model.gd`, `bike_model.gd`, `safari_model.gd`, `pickup_model.gd`, `bus_model.gd`, `recovery_model.gd`), gemeinsame Bausteine in `vehicle_model.gd`. `Truck.become(art)` tauscht das Fahrzeug aus. Die Lichtstimmung je Uhrzeit steuert die Tabelle `KEYS` in `scripts/world/day_cycle.gd`. Die Bildrate ist auf 60 begrenzt (`run/max_fps` in `project.godot`).

Das Fahrgefühl lässt sich über `garage.gd` und die Konstanten oben in `scripts/vehicle/truck.gd` abstimmen, der Untergrund über die Tabelle `SURF`, die Schlüsselstellen über `TRIAL` (gesucht werden sie in `scripts/world/trials.gd`), Motor und Getriebe in `drivetrain.gd`. Die Balance des Motorrads steht in `_balance()`. `-- fahrzeuge <Art>` misst ein Fahrzeug auf Testflächen, `-- piste <Art>` fährt es durch die echte Welt.

Menschen entstehen in `scripts/art/folk.gd` (Körper, Kleidung, Werkzeug), `scripts/art/faces.gd` (Köpfe, Gesichter, Frisuren) und `scripts/actors/figure.gd` (Bewegung), der Tagesablauf der Orte in `scripts/actors/village_life.gd`. `-- menschen out/menschen` fotografiert sie wie die Tiere, `-- gesicht <Ordner>` die Gesichter und `-- bewegung film <Ordner> <Name>` Bildfolgen der Bewegungen. `tests/run.sh ellbogen` prüft in jeder Haltung, dass kein Arm falsch herum geknickt ist, `tests/run.sh wechsel` dasselbe in den Übergängen von jeder Haltung zu jeder anderen. `tests/run.sh gangart` beobachtet alle Leute eines Spielstands bei Tag und am Abend und prüft, ob Füße rutschen oder einsinken, Bewegungen rucken oder Hände im Körper stecken, dazu eine ganze Festnahme, Gäste auf Fotopirsch, das Springseil, Baustelle, Anhalter und Impfung. `tests/run.sh steigen` misst das Ein- und Aussteigen auf jeden Platz aller Fahrzeuge samt Helm (Ellbogen, Sprünge, Rutschen, Kopf unter dem Dach); `-- steigen film <Ordner> <Fahrzeug> <Platz> [raus]` macht daraus Bildfolgen, `-- steigen fahrer <Ordner>` zeigt alle Sitzenden, `-- steigen fremde <Ordner>` die im Gegenverkehr und bei den Wilderern. Stehen, Reden, Lachen, Tanzen, Jubeln, Ausschauhalten und der Blick aufs Handy beruhen auf Bewegungsaufnahmen (Rokoko). `tests/test_mocap.gd` rechnet sie auf unsere Gelenke um und schreibt `assets/moves.res`; welche Ausschnitte verwendet werden, steht dort in `TAKES`. Beim Gehen kommen Rumpf, Kopf und Arme aus dem Bandai Namco Research Motiondataset 2: Je Gangart (normal, alt, jugendlich, feminin) ist aus zwölf Aufnahmen ein Doppelschritt gemittelt (`GAITS`, neu rechnen mit `-- mocap gang`). Die Füße rechnet `figure.gd` weiter selbst, damit nichts rutscht. Die Rohdaten beider Quellen liegen nur lokal und werden weder eingecheckt noch mitgeliefert. `-- bewegung film <Ordner> gangarten` zeigt die Gangarten. Das Ein- und Aussteigen steht in `scripts/actors/boarding.gd`; die Tabelle `PORTS` nennt je Fahrzeug Tür, Standplatz, Tritte und Griff. Die Türen schneidet `vehicle_model.gd` beim ersten Öffnen aus der Karosserie, welche es gibt, sagt `_doors()` im jeweiligen Modell.

Die Landschaft: Bodenstruktur in `shaders/terrain.gdshader` und `scripts/world/ground_texture.gd`, Pflanzen mit Varianten und Fernstufen in `scripts/art/flora.gd`, Gebäudeteile in `scripts/art/buildings.gd`, Felsen und Termitenhügel in `scripts/art/stones.gd`, Wegweiser, Wracks und Steinmännchen in `scripts/world/landmarks.gd`. Die Tests `boden`, `flora` und `bauten` fotografieren sie (`-- flora <Ordner> <Seed>`, nicht headless).

Die Hauptgeschichte: Projekte, Kapitel, Texte und Vorteile stehen in `scripts/quests/campaign.gd` (`REST` = andere Aufträge zwischen zwei Schritten, `OPEN` = Projekte zugleich), die Fahrten dazu in `build_step()` in `quest_factory.gd`. `scripts/world/bridges.gd` sucht die Brückenstellen, `bridge_work.gd` baut sie stufenweise, `building_site.gd` die Baustellen in den Orten, `scripts/art/landmark_buildings.gd` die elf Gebäude. Auf der Fahrbahn gilt `WorldGen.floor_at()` statt der Geländehöhe. Bilder: `-- aufbau bilder <Ordner> [Uhrzeit] [Stufen] [Art,Art]` und `-- bruecke 3 <Ordner> bilder` (nicht headless).

Alle Tiere entstehen in `scripts/art/fauna.gd` (Form) und `scripts/actors/critter.gd` (Bewegung). `godot --path . --resolution 800x640 res://tests/runner.tscn -- zoo out/zoo` fotografiert jede Art in fünf Posen.

## Fremde Inhalte

- Gangarten in `assets/moves.res` (Einträge `geh_…`): abgeleitet aus [Bandai-Namco-Research-Motiondataset-2](https://github.com/BandaiNamcoResearchInc/Bandai-Namco-Research-Motiondataset), © 2022 Bandai Namco Research Inc., Lizenz [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/). Geändert: gemittelt, gespiegelt, auf unsere Gelenke umgerechnet, Füße ersetzt. **Nur für nicht kommerzielle Nutzung**, das gilt damit auch für das Spiel, solange sie enthalten sind.
- Übrige Einträge in `assets/moves.res`: abgeleitet aus Bewegungsaufnahmen von Rokoko.

## Tests

`-- radio live` hört kurz in alle Sender aus `radio.txt` hinein (braucht Internet, nicht Teil der normalen Tests).

```sh
tests/run.sh            # alles, Teile laufen gleichzeitig
tests/run.sh drive pad  # nur einzelne Bereiche
```

Der Speicherordner heißt weiter `CozyTruck` (`custom_user_dir_name`), damit ältere Spielstände gefunden werden. Die Titelschrift ist Berkshire Swash (`assets/fonts`, Lizenz OFL).

Protokolle liegen danach in `out/log`. Die Tests nutzen einen eigenen Spielstand.

## Browser-Version

`tools/web.sh` baut nach `out/web`, `tools/web.sh hoch` veröffentlicht sie zusätzlich auf dem Zweig `gh-pages`. Nötig sind die Web-Exportvorlagen von Godot 4.7.2 (Variante ohne Threads).
