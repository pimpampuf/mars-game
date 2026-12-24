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

- `tools/bake_terrain.gd` berechnet das Gelände vor und schreibt nach `terrain/`.
  Nach Änderungen: `godot --headless --path . -s tools/bake_terrain.gd`, dann
  `godot --headless --path . --import`. Dateien in `terrain/` nie von Hand ändern.
- `scripts/terrain.gd` baut daraus Kacheln mit 4 Feinheitsstufen,
  `shaders/terrain.gdshader` hebt die Gitter auf die richtige Höhe.
  `Terrain.get_height(x, z)` liefert die Bodenhöhe.
- Die Karte geht von -512 bis 512 m, der Landeplatz (0, 0) ist eben. Das Umland
  außerhalb ist nur Kulisse.
- Der Sonnenstand ist fest (`scripts/sun.gd`). Geländeschatten sind dafür in die
  Oberflächentextur eingerechnet: Bei Änderung das Gelände neu berechnen. Für einen
  Tag-Nacht-Wechsel bräuchte es später eine andere Lösung.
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
  Stelle, Knie und Hüfte richten sich danach. Rhythmus nach Tempo steht oben in der Datei.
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
- `tools/bake_rocks.gd` (läuft mit `bake_terrain.gd` mit) verteilt die Felsen und
  berechnet ihre Schatten nach `terrain/rock_shadows.png`. `scripts/rocks.gd` zeigt
  sie an und macht mittlere und große in der Nähe der Figur fest.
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
- `scripts/quality_guard.gd` misst Ruckler und schaltet notfalls die Kantenglättung ab.
- Aussehen der Ladeseite: `splash.png` und `html/head_include` in `export_presets.cfg`.
- Der fertige Export prüft nicht, ob ein Objekt noch existiert. Zugriffe auf gelöschte
  Knoten zerstören dort den Speicher und lassen den Tab abstürzen.
- Neue Objekte auf dem Gelände nutzen `shaders/mars_model.gdshader`, damit sie im Schatten
  eines Hügels dunkel werden.

## Aktueller Meilenstein: M1 (Epoche 1 „Landung“)

Der Plan für M1 fehlt noch. Offen und vom Nutzer zu entscheiden: erstes Ziel nach der
Landung, wie hart das Spiel ist (kann man sterben?), womit die Epoche endet.
Bis dahin nur bauen, was der Nutzer ausdrücklich nennt:

- Kapsel betreten und verlassen (0.1.1)
- Kapsel außen und innen realistisch (0.1.2)
- Astronaut im Stil der Kapsel mit neuen Bewegungen (0.1.3)
- Karte und Mars schöner und realistischer (0.1.4)

**Noch nicht freigegeben:** Sauerstoff, Inventar, Bausystem, NPCs, Menüs.

**Für später gemerkt:** Der Mars soll realistischer aussehen.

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
- [ ] Neuer Astronaut (0.1.3) auf dem iPad geprüft
