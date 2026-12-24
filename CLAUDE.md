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
  ändern. Blender läuft als Python-Modul: `pip install bpy` (Python 3.13), dann z. B.
  `python tools/blender/lander.py .` Die möglichen Schalter stehen oben in jeder Datei.
  - `astronaut.py`: selbst gebaut im Stil der Kapsel, gleiche Materialien aus `kit.py`, Schalen und
    Faltenbälge aus `shells.py`. Jedes Teil hängt an einem Knochen (`m.bone`). Keine NASA-Logos.
  - `lander.py`, `interior.py`: selbst gebaut, Bausteine und Materialien in `kit.py`.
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
- `scripts/interactable.gd`: Alles, was man benutzen kann, bekommt so einen Knoten. Knopf
  und Taste E zeigt `scripts/main.gd` von selbst an.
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

### Plan: VORSCHLAG, wartet auf das OK des Nutzers. Vorher nichts davon bauen.

Der Nutzer plant in einem anderen Chat weiter und bringt die Ergebnisse mit. Grundlage dafür ist `SPIELSTAND.md`,
bei sichtbaren Änderungen am Spiel dort nachtragen.

**Idee:** Man landet allein, die Fracht liegt verstreut. Immer derselbe Ablauf: hingehen, Teil holen, zur Kapsel
tragen, aufstellen. Jedes Teil macht den nächsten Weg möglich.

- **Erstes Ziel:** Strom, eine Solaranlage neben der Kapsel.
- **Sterben:** nicht endgültig. Ohne Luft wird man ohnmächtig und wacht in der Kapsel auf, das getragene
  Teil bleibt draußen liegen.
- **Ende:** Das erste Wohnmodul steht, man verbringt die erste Nacht darin.
- **Luft:** Tank 3 Minuten, mit dem Sauerstoffgerät 6. Sprinten verbraucht doppelt. In der Kapsel füllt er sich.
- **Tragen:** immer nur ein Teil in den Händen, rund 2,8 m/s, ohne Sprint. Kein Inventar, Plätze zum
  Aufstellen sind fest vorgegeben.

Ziele, alle vom Start aus sichtbar und im Spiel abgelaufen (Zeit für den einfachen Weg im normalen Lauf):

| Ziel | Ort (x, z) | Weg | Was es bringt |
|---|---|---|---|
| 1 Strom | (19, -7) neben der Kapsel | | Kapsel läuft, Funk zeigt die Frachtkisten |
| 2 Luft | (178, 2) Hügel rechts, 45 m hoch | 55 s | Sauerstoffgerät, größerer Tank |
| 3 Wasser | (-334, -25) Dünen links | 90 s | Ofen holt Wasser aus dem Sand, Kanister zurücktragen |
| 4 Zuhause | (-57, -225) Berg vorne, 98 m hoch | 93 s | Wohnmodul, Bauplatz (30, -17) noch einebnen |

Mit 3 Minuten Luft schafft man nur Ziel 2 (hin und mit Teil zurück rund 123 s), nicht 3 (212 s) und 4 (206 s).
Auf den Berg geht es geradeaus nicht, bei (-39, -162) und (3, -171) ist eine Stufe zu steil. Begehbar ist der
Bogen links herum: (-25, -48), (-56, -88), (-85, -128), (-75, -154), (-98, -190), (-98, -230).

Schritte:

1. 0.1.6 Zielanzeige, Tragen, Solaranlage
2. 0.1.7 Luft mit Atemgeräusch und Ohnmacht, erste Frachtkiste. **Danach entscheidet der Nutzer, ob der Kern
   Spaß macht**, erst dann weiter
3. 0.1.8 Start in der Kapsel, Funksprüche als Text, automatisches Speichern
4. 0.1.9 Wasser in den Dünen
5. 0.1.10 Wohnmodul mit Innenraum, Ende der Epoche
6. 0.1.11 Ton: Schritte, Wind, Geräte, Funk
7. 0.1.12 Landeanflug als Einstieg, Feinschliff

Nicht in Epoche 1: Inventar, freies Bauen, NPCs, Menüs, Fahrzeuge, Hunger, Tag und Nacht.

**Noch nicht freigegeben:** Sauerstoff, Inventar, Bausystem, NPCs, Menüs.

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
- [ ] Plan für M1 vom Nutzer bestätigt
