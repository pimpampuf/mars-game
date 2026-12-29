# Eis-Mafia

Eigenes Spiel neben dem Mars-Spiel, eigenes Godot-Projekt (4.7.2, Forward+). Mehrspieler für den Mac, 8 Familien zu je 3 (Lücken füllen Bots, auf Wunsch nicht im eigenen Team),
freie Plätze spielen Bots. Regeln: Spielplan https://claude.ai/artifact/4evwQFYMvmCtgpmDSHTTGo

- **Zahlen und Preise:** alle in `scripts/data.gd`.
- **Aufbau:** `sim.gd` rechnet die Regeln (nur beim Gastgeber), `bots.gd` die Bots, `chr.gd`/`veh.gd` Laufen und Fahren,
  `view.gd` mit `puppet.gd`, `veh_view.gd`, `city_view.gd`, `fx.gd` zeigt alles, `hud.gd` und `menu.gd` Anzeigen,
  `net.gd` Mehrspieler (UDP 24870, Suche im WLAN 24871), `link.gd` der umgekehrte Weg (24872): Lässt der Mac des Gastgebers
  niemanden herein, ruft er selbst alle im WLAN an, und das Spiel läuft über diese Leitung.
- **Im Eiswagen:** Ich-Sicht (`main.gd` `_ego_cam`, Hände in `ego.gd`). Wer hinten herumläuft, hat `roof` = Wagen und `lp.y` < 1
  (`Chr.inside()`), Orte und Hindernisse stehen in `veh.gd` (`STATIONS`, `STUFF`). Schüsse gehen nur durch Fenster und offene Türen.
- **Stadt:** `city.gd` baut die runde Insel, `lager_plan.gd` das Lager innen, `karte.gd` die Karten, `quality.gd` die Schärfe.
- **Modelle:** `tools/export.py` (Blender als Python-Modul), danach `tools/pack_models.gd`. Töne: `tools/make_sounds.py`.
- **Prüfen:** `godot --path . -- --test=look --out=<Ordner>` macht Bilder (auch kampf, wagen, laden, rest, je mit 2 am Ende, innen bis innen4, stadt0 bis stadt5, karte),
<<<<<<< HEAD
  `--test=net --role=host` und `--role=client` gleichzeitig prüft den Mehrspieler, `tools/simtest.gd` lässt Bots ganze Runden spielen.
- **Mac-Fassung:** Einmal je Rechner `python -I tools/mac_uuid.py <Vorlagen>/macos.zip`, dann `godot --headless --path . --export-release Mac build/Eis-Mafia-Mac.zip`. Sie ist nicht bei Apple angemeldet,
=======
  `--test=net --role=host` und `--role=client` gleichzeitig prüft den Mehrspieler (mit `--kampf` Schießen, Nachladen, Werfen, Schlagen), `tools/simtest.gd` lässt Bots ganze Runden spielen.
- **Mac-Fassung:** `godot --headless --path . --export-release Mac build/Eis-Mafia-Mac.zip`. Sie ist nicht bei Apple angemeldet,
>>>>>>> origin/claude/project-thread-ze74mn
  deshalb muss man sie beim ersten Mal in den Systemeinstellungen freigeben.
