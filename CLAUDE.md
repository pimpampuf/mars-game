# Mars-Game

## Vision

3D-Spiel in Godot 4 (GDScript). Man landet als Astronaut auf dem Mars und baut
über 5 Epochen eine Zivilisation auf:

1. Landung
2. Außenposten
3. Kolonie
4. Gesellschaft
5. Terraforming

Die Figur ist ein Mensch ohne Alter. Vorbilder: The Planet Crafter, Subnautica,
Surviving Mars. Zielplattform ist später der PC.

## Zusammenarbeit

- Claude programmiert, der Nutzer designt und testet. Der Nutzer kann nicht
  coden: Alles, was er selbst tun muss, Schritt für Schritt auf Deutsch erklären.
- Der Nutzer hat aktuell nur ein iPad Air 5 (M1) und testet in Safari über GitHub Pages.
- Kleine Schritte. Jeden Schritt: auf Fehler prüfen, committen, dann sagen, was
  zu testen ist.
- Nichts bauen, was nicht zum aktuellen Meilenstein gehört.
- Geprüfte Schritte immer direkt auf `main` pushen (vom Nutzer dauerhaft erlaubt).
- Ehrlich berichten: Was nur in der Cloud geprüft wurde, ist nicht auf dem iPad
  geprüft. Vor allem die Bildrate lässt sich nur auf dem iPad beurteilen.

## Technik-Regeln

- Godot **4.7.2 stable**, GDScript. Lokal und in GitHub Actions dieselbe Version.
- Renderer: **Compatibility** (`gl_compatibility`), auch für Mobile.
- Web-Export **ohne Threads** (`variant/thread_support=false`), weil GitHub Pages
  die nötigen Header für Threads nicht setzt.
- Steuerung immer doppelt: Touch (iPad) und Tastatur/Maus (PC).
- Mars-Schwerkraft: 3,71 m/s².
- GitHub Actions baut bei jedem Push auf `main` und veröffentlicht auf GitHub Pages.

## Aufbau

- **Der Mars ist ein echter Ort** im Gale-Krater am Fuß des Mount Sharp (Quellen in `QUELLEN.md`).
  Berechnet wird er außerhalb von Godot, das Ergebnis liegt in `terrain/`, dort nie etwas von Hand
  ändern. Braucht `pip install rasterio numpy scipy pillow` und einen Datenordner außerhalb des Projekts:
  1. `python -I tools/mars/fetch.py <Daten>` lädt die Mars-Daten (nur beim ersten Mal, rund 250 MB)
  2. `python -I tools/mars/bake_map.py <Daten>` macht Höhen, Farbe, Licht, Umland und Horizont
  3. `python -I tools/mars/bake_ground.py <Daten>` macht die Nahaufnahmen des Bodens und die Wolken
  4. `python -I tools/mars/bake_rocks.py <Daten>` macht Formen, Verteilung und Schatten der Felsen
  5. `godot --headless --path . -s tools/pack_terrain.gd -- <Daten>/work` packt alles für Godot ein
  Die Schritte 2 bis 5 nehmen auch einzelne Teile (steht oben in jeder Datei). **Nach
  `bake_map.py textures` immer `bake_rocks.py place`**, sonst fehlt die Dichte der kleinen Steine.
- `scripts/terrain.gd` baut daraus Kacheln, die in der Ferne gröber werden, `shaders/terrain.gdshader`
  hebt die Gitter auf die richtige Höhe. `Terrain.get_height(x, z)` liefert die Bodenhöhe.
- Die Karte geht von -512 bis 512 m, Start ist (0, 0). Dahinter kommt Kulisse: bis 6 km ein grobes
  Netz (`terrain_outer.gdshader`), danach ein Panorama auf einem Zylinder (`horizon.gdshader`).
- Der Sonnenstand ist fest (`scripts/sun.gd`), Licht und Schatten sind eingerechnet. Bei Änderung alles
  neu berechnen. Für einen Tag-Nacht-Wechsel bräuchte es später eine andere Lösung.
- **Farben in Shadern:** Der Compatibility-Renderer erwartet ALBEDO, EMISSION und Himmelsfarbe
  sRGB-kodiert. Die Shader rechnen linear und geben `encoded(...)` aus. Licht und Dunst stehen in
  `shaders/atmosphere.gdshaderinc` und müssen zu `tools/mars/bake_map.py` passen.
- Aussehen des Bodens: `ground_look.gdshaderinc` (Satellitenbild, Licht) und `ground_detail.gdshaderinc`
  (Nahaufnahmen, mit der Entfernung größer gelegt).
- Die Bilder in `terrain/` sind als **ASTC** verdichtet, das liest jeder Apple-Chip direkt. PC-Grafikkarten
  können das meist nicht: Für die PC-Version in `pack_terrain.gd` auf BC7 umstellen.
- **Versionen:** `0.<Meilenstein>.<Update>`, Stand steht in `config/version` in
  `project.godot`. Bei jedem Update, das der Nutzer testet, hochzählen und oben in
  `CHANGELOG.md` in einfachem Deutsch eintragen. Fehlt der Eintrag, bricht der Bau ab.
  Reine Änderungen an Doku oder Code ohne sichtbare Wirkung zählen nicht hoch.
- Der Bau benennt die Spieldaten nach Version und Baunummer
  (`tools/stamp_web_build.py`), damit Safari keine alte Fassung zeigt.
- `scripts/player.gd` ist die Figur samt Kamera. Alle Werte zum Spielgefühl
  (Tempo, Sprung, Empfindlichkeit) stehen dort oben als Konstanten.
- `scripts/astronaut_model.gd` lädt das Modell, `scripts/astronaut_motion.gd` berechnet in jedem
  Bild die Haltung, fertige Animationen gibt es nicht. Aufgesetzte Füße bleiben fest an ihrer
  Stelle. Die Höhe der Hüfte folgt dem stehenden Bein, damit es bergab nicht einknickt, das freie
  Bein schwingt von der Hüfte aus. Rhythmus nach Tempo steht oben in der Datei.
- `scripts/gait_data.gd` enthält Gang und Lauf echter Menschen und kommt aus
  `tools/gait/bake_gait.py` (Aufnahmen der CMU, Quelle in `QUELLEN.md`). Nie von Hand ändern.
- **Modelle** kommen aus `tools/blender/*.py` und liegen fertig in `models/`, dort nie von Hand
  ändern. Blender läuft als Python-Modul: `pip install bpy==5.2.6` (Python 3.13), dann z. B.
  `python tools/blender/lander.py .` Die möglichen Schalter stehen oben in jeder Datei. Andere
  Blender-Versionen wickeln die Texturen anders ab, dann passt das eingebackene Licht nicht mehr.
  - `astronaut.py`: selbst gebaut im Stil der Kapsel, gleiche Materialien aus `kit.py`, Schalen und
    Faltenbälge aus `shells.py`. Jedes Teil hängt an einem Knochen (`m.bone`). Keine NASA-Logos.
  - `props.py`: Fracht, Geräte, Wrackteile. `habitat.py`: Wohnmodul außen und innen, bei Tag und Nacht.
  - `lander.py`, `interior.py`: selbst gebaut, Bausteine und Materialien in `kit.py`.
  - `leak.py`: Loch und Reparaturkasten der Startszene, läuft über `interior.py` mit. Mit `--leak` rechnet es nur
    diese neu, das Licht im Raum bleibt.
  - Sonne und Umgebungsschatten sind eingebacken: Bei neuem Sonnenstand oder Standort der
    Kapsel beide neu laufen lassen (je rund 5 Minuten).
  - Nach dem Backen `godot --headless --path . --import`. Texturen verlustbehaftet mit Mipmaps.
- `shaders/mars_model.gdshader` zeichnet Astronaut und Kapsel außen samt Himmelsspiegelung.
- `scripts/touch_controls.gd` ist Joystick, Wischfläche und Knöpfe. Fingerbewegungen
  dort selbst berechnen: `event.relative` vermischt im Browser die Finger.
- **Keine Echtzeit-Schatten einschalten:** Im Compatibility-Renderer wird das Gelände
  dann doppelt gezeichnet und die Farben überstrahlen. Bewegte Objekte bekommen ihren
  Schatten über `scripts/silhouette_shadow.gd`.
- `scripts/rocks.gd` zeigt die Felsen: große und mittlere haben feste Plätze, in der Nähe der Figur sind
  sie fest. Kleine Steine und Kiesel sind ein Muster, das mit der Kamera mitwandert
  (`scripts/stone_carpet.gd`). Schatten sind bis rund 45 m echte Umrisse (`rock_shadow.gdshader`),
  danach übernimmt `terrain/rock_shadows.res`.
- `scripts/footprints.gd` und `scripts/step_dust.gd` hängen am Signal `stepped` der Figur: Fußspuren
  (die letzten 300) und Staub.
- `scripts/lander.gd` ist das Landemodul. Unter `Lander.SITE` ist der Boden eingeebnet:
  Bei neuem Standort das Gelände neu berechnen.
- `scripts/capsule_interior.gd` ist der Innenraum. Er sitzt an der echten Stelle in der
  Kapsel, sichtbar ist aber immer nur innen oder außen (`Lander.show_interior`). Er darf
  deshalb größer sein als die Hülle. Das Licht steckt fertig in `models/interior_light.png`,
  `shaders/interior.gdshader` ergänzt nur Spiegelungen. Die Maße stehen in der `.gd` und in
  `interior.py`, beide müssen gleich sein. Innen gilt statt der Physik nur ein Kreis, in dem
  man laufen kann.
- `scripts/leak_scene.gd` ist die Startszene „Das Leck“ mit Zeit, Tod und Neustart, die Zahlen stehen dort oben.
  `scripts/cabin_alarm.gd` macht Licht, Funken, Luftzug, Bildschirme und Ton dazu, `scripts/patch.gd` den Flicken
  (Kasten, Hand, Loch), `scripts/vision.gd` die trübe Sicht. Das Schwarzblenden macht `scripts/main.gd`.
- **Alarmlicht:** `interior.py` backt neben dem normalen Licht `models/interior_alarm.png` (Rot = Tageslicht, Grün =
  Warnlampen, Blau = Notlicht). Gemischt wird in `shaders/cabin_light.gdshaderinc` über den globalen Wert `cabin_light`.
- `scripts/mission.gd` ist der Ablauf der Demo nach der Startszene mit allen Orten, `scripts/cargo.gd` ein tragbares Teil,
  `scripts/prop.gd` jeder Gegenstand aus `models/props.glb`, `scripts/suit.gd` die Luft, `scripts/radio.gd` die Funksprüche,
  `scripts/hud.gd` alle Anzeigen, `scripts/save_game.gd` der Spielstand, `scripts/habitat.gd` das Wohnmodul.
- `scripts/ground_shadow.gd` macht den Schatten stehender Gegenstände. Abdunkeln durch Malnehmen geht nicht, weil die
  Tonwertkurve auch Weiß verändert, deshalb zeichnet der Shader den Boden noch einmal ohne Sonne.
- Was auf der Ebene der Figur liegt, darf ihr Schattenbild (`player_mask`) nicht lesen, das verbietet der Browser.
- `scripts/sound.gd` (Autoload `Sound`) spielt alle Töne, Lautstärken stehen dort. Die Dateien in `sounds/` berechnet
  `tools/audio/make_sounds.py`, der Flicken kommt aus `tools/patch/make_patch.py`.
- **Loch in der Wand:** `shaders/interior_hole.gdshader` lässt aus, was in `models/hole.png` innerhalb des Umrisses
  liegt. Er gilt nur für die eine Wandplatte („Wall“ in `interior.glb`), weil Aussparungen auf dem iPad Leistung
  kosten.
- `scripts/start_screen.gd` ist „Tippen zum Starten“ oder „Weiterspielen“. Es reagiert beim Loslassen, weil Safari erst dann Ton erlaubt.
- `scripts/test_button.gd` (nur mit `?test` in der Adresse) und die Zeile oben links sind nur zum Testen, vor der fertigen
  Epoche entfernen.
- `scripts/interactable.gd`: Alles, was man benutzen kann, bekommt so einen Knoten. Knopf
  und Taste E zeigt `scripts/main.gd` von selbst an. Mit `needs_look` muss man auch hinschauen, das gilt für
  alles in der Kapsel.
- Beim Laden zeichnet `main.gd` hinter dem schwarzen Bild erst draußen, dann drinnen. Der Schatten der Kapsel am
  Boden entsteht nur in diesen ersten Bildern.
- Über dem Landemodul steht ein Lichtstrahl (`shaders/beam.gdshader`), weil man das
  Modul selbst nur von rund einem Viertel der weiter entfernten Fläche sieht.
- `scripts/quality_guard.gd` misst die Bildrate und spart notfalls: erst Kantenglättung, dann Auflösung.
- Aussehen der Ladeseite: `splash.png` und `html/head_include` in `export_presets.cfg`.
- Der fertige Export prüft nicht, ob ein Objekt noch existiert. Zugriffe auf gelöschte
  Knoten zerstören dort den Speicher und lassen den Tab abstürzen.
- Neue Objekte auf dem Gelände nutzen `shaders/mars_model.gdshader`, damit sie im Schatten
  eines Hügels dunkel werden.

## Aktueller Meilenstein: M1 (Epoche 1 „Landung“)

Schon gebaut:

- Kapsel betreten und verlassen (0.1.1)
- Kapsel außen und innen realistisch (0.1.2)
- Astronaut im Stil der Kapsel mit neuen Bewegungen (0.1.3)
- Karte und Mars schöner und realistischer (0.1.4)
- Beine knicken bergab nicht mehr ein (0.1.5)
- Startszene Schritt 1: Loch, Reparaturkasten, Flicken, 30 Sekunden (0.1.6)
- Ganze Demo: Startszene mit Alarm und Ton, Strom, Funk, Luft, Wasser, Wohnmodul, Speichern (0.1.7)

### Startszene „Das Leck“: vom Nutzer entworfen und freigegeben, nach jedem Schritt testet er

Man wacht nach dem Absturz in der Kapsel auf und dichtet ein Loch in der Wand mit einem Flicken aus dem
Reparaturkasten ab.

- Keine Anleitung: kein Text, keine Stimme, keine Zielanzeige. Nur der Knopf „Benutzen“ erscheint in der Nähe, am Loch
  erst mit dem Flicken in der Hand. Aufschriften auf Geräten („REPARATUR“, „DRUCK“) sind in Ordnung.
- Das Loch ist die ganze Zeit da und deutlich als Loch zu erkennen. Der Flicken bleibt darauf kleben.
- **30 Sekunden**, drei Phasen zu je 10: Alarm, rotes Licht, Druck fällt / Notsystem springt an, Rauschen wird
  lauter / Sicht verschwimmt, schwerer Atem, man wird langsamer. Danach Tod, kurz schwarz, alles auf Anfang.
- Der Alarm darf das Zischen nicht übertönen. Alles muss auch ohne Ton lösbar sein.
- Mit dem Abdichten gehen Alarm, Zischen und Warnlicht aus, es wird still, die Lampen gehen an. Die Schäden bleiben
  sichtbar (der Nutzer am 28.12.2026: „es soll wirklich kaputt sein“).

### Demo (0.1.7)

Der Nutzer wollte am 28.12.2026 ohne Zwischentests „eine fertige 20 Minuten Demo“. Grundlage war der Vorschlag Strom, Luft,
Wasser, Zuhause. Ablauf, Zahlen und offene Fragen stehen in `SPIELSTAND.md`, bei sichtbaren Änderungen dort nachtragen.

- Auf den Berg geht es geradeaus nicht, bei (-39, -162) und (3, -171) ist eine Stufe zu steil. Der begehbare Bogen steht
  als `CLIMB` in `mission.gd`.
- Nicht in Epoche 1: Inventar, freies Bauen, NPCs, Menüs, Fahrzeuge, Hunger, Tag und Nacht draußen.
- Noch offen: Landeanflug als Einstieg, Schäden außen, Feinschliff nach dem Test des Nutzers.

## Stand

- [x] Geprüft: Godot läuft headless in der Cloud, Web-Export klappt und startet
      in Chromium
- [x] Plan vom Nutzer bestätigt
- [x] Testszene und GitHub-Actions-Ablauf gebaut, in Chromium geprüft
- [x] Testszene läuft auf dem iPad mit stabilen 60 FPS
- [x] Gelände gebaut, in Chromium geprüft
- [x] Gelände auf dem iPad vom Nutzer abgenommen (iPad Air 5, M1)
- [x] Himmel, Sonne, Nebel gebaut, in Chromium geprüft
- [x] Himmel, Sonne, Nebel vom Nutzer abgenommen, 60 FPS auf dem iPad
- [x] Astronaut, Kamera, Steuerung gebaut, in Chromium geprüft
- [x] Astronaut, Kamera, Steuerung vom Nutzer abgenommen, 60 FPS auf dem iPad
- [x] Felsen und Landemodul gebaut, in Chromium geprüft
- [x] Felsen und Landemodul vom Nutzer abgenommen, 60 FPS auf dem iPad
- [x] Feinschliff gebaut (Kantenglättung, Ladebild, Lichtstrahl, Schatten auf der Figur)
- [x] M0 fertig (0.0.7). Zu Bildrate, Rucklern und Vollbild gab es keine Rückmeldung
- [x] Kapsel betreten und verlassen (0.1.1), Kapsel innen und außen (0.1.2) vom Nutzer abgenommen.
      Der NASA-Astronaut aus 0.1.2 gefiel nicht. Zur Bildrate gab es keine Rückmeldung
- [x] Neuer Astronaut (0.1.3) und neuer Mars (0.1.4) vom Nutzer abgenommen („Sehr gut“), nur die
      Beine knickten bergab zu stark ein. Zur Bildrate gab es keine Rückmeldung
- [x] Neue Beinbewegung (0.1.5) vom Nutzer abgenommen („Passt“). Zur Bildrate gab es keine Rückmeldung
- [x] Startszene „Das Leck“ vom Nutzer entworfen, Plan dafür bestätigt
- [ ] Startszene und Demo (0.1.7) gebaut, von einem Testprogramm durchgespielt, wartet auf den Test des Nutzers.
      Ungeprüft: Bildrate und Speicher auf dem iPad, Klang der Töne, echte Spielzeit
