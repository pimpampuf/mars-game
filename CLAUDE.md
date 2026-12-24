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
- Geprüfte M0-Schritte dürfen direkt auf `main` gepusht werden (vom Nutzer erlaubt).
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
- Die Versionsnummer im Bild ist die laufende Nummer des GitHub-Baus. Der Bau setzt
  sie ein und benennt die Spieldaten danach (`tools/stamp_web_build.py`), damit
  Safari keine alte Fassung aus dem Zwischenspeicher zeigt.
- `scripts/player.gd` ist die Figur samt Kamera. Alle Werte zum Spielgefühl
  (Tempo, Sprung, Empfindlichkeit) stehen dort oben als Konstanten.
- `scripts/astronaut_model.gd` baut den Platzhalter-Astronauten aus einfachen Formen.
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
- Über dem Landemodul steht ein Lichtstrahl (`shaders/beam.gdshader`), weil man das
  Modul selbst nur von rund einem Viertel der weiter entfernten Fläche sieht.
- `scripts/quality_guard.gd` misst Ruckler und schaltet notfalls die Kantenglättung ab.
- Aussehen der Ladeseite: `splash.png` und `html/head_include` in `export_presets.cfg`.
- Der fertige Export prüft nicht, ob ein Objekt noch existiert. Zugriffe auf gelöschte
  Knoten zerstören dort den Speicher und lassen den Tab abstürzen.
- Objekte auf dem Gelände nutzen `shaders/mars_object.gdshader`, damit sie im Schatten
  eines Hügels dunkel werden.

## Aktueller Meilenstein: M0 (Technik-Test)

- Hügeliges Mars-Gelände mit Kratern und Felsen, ca. 1 x 1 km
- Marshimmel, tiefe Sonne, leichter Staubnebel
- Astronaut (Platzhalter): laufen, sprinten, springen
- Wechsel zwischen Ego- und 3rd-Person-Kamera (Taste V)
- Landemodul als Orientierungspunkt
- Touch: links Joystick, rechts wischen zum Umsehen, Buttons für Springen,
  Sprint und Kamera
- Läuft flüssig auf dem iPad

**Nicht in M0:** Sauerstoff, Inventar, Bausystem, NPCs, Menüs.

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
- [ ] Feinschliff auf dem iPad geprüft, danach ist M0 fertig
