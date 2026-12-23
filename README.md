# CozyTruck

**Im Browser spielen: https://joergsf4.github.io/Savanne/**

Auf einem Rechner am besten mit Chrome, Edge oder Firefox, mit Tastatur oder Gamepad (einmal eine Taste drücken, damit der Browser es erkennt). Der erste Aufruf lädt rund 10 MB. Der Spielstand bleibt im Browser. Gegenüber der Desktop-Version fehlen einige Lichteffekte, und das Autoradio zeigt keine Liedtitel. Die Seite ist für Suchmaschinen gesperrt (`noindex`, steht in `export_presets.cfg`).

Low-Poly-Spiel für Godot 4.7: Mit dem Geländewagen durch eine prozedural erzeugte afrikanische Savanne fahren, liefern, bergen und helfen.

## Starten

```sh
godot --path .
```

Oder das Projekt im Godot-Editor öffnen und F5 drücken.

## iPhone und iPad

Dieselbe Adresse in Safari öffnen und das Gerät quer halten. Links liegt das Lenkrad, rechts Gas und Bremse (weiter oben gedrückt heißt kräftiger), oben Karte, Tagebuch, Radio, Antrieb und Licht. Was gerade zu tun ist, steht auf einer Tafel in der Mitte, die man antippt. Wischen auf der freien Fläche dreht die Kamera. Vollbild gibt es über Teilen, „Zum Home-Bildschirm“; diese App hat einen eigenen Spielstand. Ein verbundenes Gamepad blendet die Knöpfe aus.

Die Finger bedient `scripts/ui/touch_pad.gd`, die Schriftgröße richtet `Game.fit()` nach dem Bildschirm. `scripts/core/quality.gd` hält auf solchen Geräten die Bildrate, indem es die Auflösung der 3D-Ansicht anpasst. Test: `tests/run.sh touch`, mit Bildern über `-- touch <Ordner> [BreitexHöhe]` (nicht headless).

## Vorführung

Wer den Titel ein paar Sekunden in Ruhe lässt, bekommt die Savanne vorgeführt: Der Wagen fährt von selbst durch elf Szenen vom Morgen bis in die Nacht, etwa neben rennenden Zebras, vorbei an Elefanten im Sonnenuntergang oder zum Dorffeuer. „Savanne anschauen“ im Hauptmenü startet sie sofort. Jede Taste holt das Menü zurück. Gespeichert wird dabei nichts. Szenen, Uhrzeiten und Dauer stehen oben in `scripts/core/attract.gd`.

## Himmel

Die Haufenwolken sind echte Volumen: `shaders/cloud_bake.gdshader` tastet eine 3D-Dichte ab und schreibt das Ergebnis streifenweise in eine Himmelskarte (etwa eine Sekunde je Karte), `scripts/world/clouds.gd` blendet weich von Karte zu Karte. Himmel, Wasserspiegelung und Sterne lesen dieselbe Karte. Nachts lösen sich die Wolken weitgehend auf. Der Sternenhimmel (`scripts/world/night_sky.gd`) zeigt die hellsten echten Sterne an ihrem Platz, etwa das Kreuz des Südens, Skorpion und Orion, dazu rund 9000 erfundene schwache, die Milchstraße, die Magellanschen Wolken und ab und zu eine Sternschnuppe. Er dreht sich einmal am Tag wie knapp südlich des Äquators. Probebilder ohne Welt: `-- himmel <Ordner>` (nicht headless).

## Spielen

- An jedem Ort steht ein Schwarzes Brett. Im Ort anhalten und **A** drücken: Aufträge, Tanken, an Werkstatt und Rangerstation auch Reparatur. Umbauten gibt es in der Werkstatt.
- Unterwegs kommen Funksprüche mit Notfällen herein.
- Das goldene Dreieck im Kompass zeigt zum Ziel. Suchgebiete sind auf der Karte als Kreis markiert.
- Im Tagebuch stehen der laufende Auftrag mit seinen Schritten, offene Aufträge bekannter Orte und alles Vergangene mit Status. Offene Aufträge lassen sich dort direkt annehmen.
- Diesel ist an den Zapfsäulen (Werkstatt und zwei Tankstellen, Symbol auf der Karte) am billigsten. Bei Reserve zeigt der Kompass den Weg dorthin.
- Fracht und Fahrgäste mögen kein Gerüttel. Wer langsam fährt, bekommt den vollen Lohn.
- Ein Zeitlimit gibt es nur bei medizinischen Aufträgen. Wer zu spät kommt, hilft trotzdem noch, verdient aber weniger.
- Anhänger: Auto mit Platz hinter dem Heck abstellen und **A** halten. Mit Anhänger früher bremsen, weit ausholen und langsam rückwärts fahren. Kippt er um, stellt das Aufrichten das ganze Gespann wieder hin.
- Wildhüter: Aufträge an der Rangerstation. Zwei Wildhüter fahren mit, das Ziel ist ein Lager (leise anfahren, Rauch beachten), ein flüchtender Wagen (dranbleiben, nicht rammen) oder eine Straßensperre (rechtzeitig da sein). Geschossen wird nicht.
- Abholen und Abgeben: Ein gelber Ring mit Pfeil zeigt die Stelle. Im Ring genügt [A]; von weiter weg geht es im Ort auch über das Ortsmenü.
- Autoradio: echte Livesender aus Kenia und Tansania. Es ist bei jedem Start aus und verbindet sich erst nach dem Einschalten; dabei sieht der Sender wie bei jedem Webradio die IP-Adresse. Weit weg von Orten rauscht es. Ohne Internet läuft das Spiel normal weiter. Sender stehen in `radio.txt` (nur MP3) und lassen sich dort ergänzen; für die Browser-Version muss ein Sender außerdem HTTPS und den Zugriff fremder Seiten (CORS) erlauben. Wer das Spiel veröffentlicht, braucht vorher die Erlaubnis der Sender.
- Dörfer: Tagsüber wird Hirse gestampft, gekocht, Wasser geholt, geerntet, verkauft, gefegt und geschwatzt. Kinder spielen Fußball, Fangen und Seilspringen und kommen winkend angelaufen, wenn der Wagen langsam vorbeikommt. In manchen Orten hält ein Safaribus mit Touristen, die alles fotografieren, auch den Wagen. Ab etwa 17:40 Uhr trifft sich das Dorf am Feuer, nach 21:30 Uhr schläft es. Wer im Weg steht, springt zur Seite.
- Tiere: Löwen, Nashörner, Elefanten, Zebras, Gnus und viele mehr leben in der Steppe, Flusspferde, Krokodile und Flamingos am Wasser. Sie grasen, ruhen und heben den Kopf, wenn der Wagen kommt. Wer schnell heranfährt, jagt die ganze Herde auf; wer schleicht, kommt nah heran. Kuhreiher, Kronenkraniche, Perlhühner, Gabelracken, Geier und Flamingos fliegen auf und landen ein Stück weiter.
- Pisten queren den Fluss an flachen Furten. Tieferes Wasser bremst stark.
- Feststecken: 4L einlegen, Sperren schließen, wenig Gas geben. Sonst die Winde an einen Baum hängen und das Auto herausziehen.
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
| Licht | D-Pad links | H |
| Kamera | Y | C |
| Autoradio: an, nächster Sender (halten: aus) | L3 (linker Stick) | B |
| Tagebuch | R3 (rechter Stick) | T |
| Karte / Pause | View / Menu | M / Esc |

## Aufbau

| Ordner | Inhalt |
|---|---|
| `scripts/core` | Ablauf, Spielzustand, Eingabe, Speichern |
| `scripts/world` | Kartengenerator, Pistennetz, Terrain, Orte, Tageszeit |
| `scripts/vehicle` | Federung, Reifen, Antrieb, Anhänger, Winde, Kamera, Staub |
| `scripts/quests` | Aufträge: Datenmodell, Erzeugung, Ablauf |
| `scripts/actors`, `scripts/art` | Menschen, Herden, Wildtiere, Wilderer, alle Modelle als Code |
| `scripts/audio` | Klangsynthese |
| `scripts/ui` | HUD, Karte, Menüs |
| `shaders` | Boden, Pflanzen, Himmel, Wasser, Autolack |

Das Automodell steht in `scripts/art/truck_model.gd`. Die Lichtstimmung je Uhrzeit steuert die Tabelle `KEYS` in `scripts/world/day_cycle.gd`. Die Bildrate ist auf 60 begrenzt (`run/max_fps` in `project.godot`).

Das Fahrgefühl lässt sich über die Konstanten oben in `scripts/vehicle/truck.gd` abstimmen, der Untergrund über die Tabelle `SURF`, Motor und Getriebe in `drivetrain.gd`.

Menschen entstehen in `scripts/art/folk.gd` (Aussehen, Kleidung, Werkzeug) und `scripts/actors/figure.gd` (Bewegung), der Tagesablauf der Orte in `scripts/actors/village_life.gd`. `-- menschen out/menschen` fotografiert sie wie die Tiere.

Alle Tiere entstehen in `scripts/art/fauna.gd` (Form) und `scripts/actors/critter.gd` (Bewegung). `godot --path . --resolution 800x640 res://tests/runner.tscn -- zoo out/zoo` fotografiert jede Art in fünf Posen.

## Tests

`-- radio live` hört kurz in alle Sender aus `radio.txt` hinein (braucht Internet, nicht Teil der normalen Tests).

```sh
tests/run.sh            # alles, Teile laufen gleichzeitig
tests/run.sh drive pad  # nur einzelne Bereiche
```

Protokolle liegen danach in `out/log`. Die Tests nutzen einen eigenen Spielstand.

## Browser-Version

`tools/web.sh` baut nach `out/web`, `tools/web.sh hoch` veröffentlicht sie zusätzlich auf dem Zweig `gh-pages`. Nötig sind die Web-Exportvorlagen von Godot 4.7.2 (Variante ohne Threads).
