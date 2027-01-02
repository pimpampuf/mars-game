# Eis-Mafia

Eigenes Spiel neben dem Mars-Spiel, eigenes Godot-Projekt (4.7.2, Forward+). Mehrspieler für den Mac, 8 Familien zu je 3 (Lücken füllen Bots, auf Wunsch nicht im eigenen Team),
freie Plätze spielen Bots. Regeln: Spielplan https://claude.ai/artifact/4evwQFYMvmCtgpmDSHTTGo

- **Zahlen und Preise:** alle in `scripts/data.gd`.
  Vorräte sind absichtlich knapp (`TUB_N`, `BASE_START`, `BASE_MAX`), damit man alle rund 3 Halte einkaufen muss. `STACK` sagt, was sich in den Taschen stapelt (`Chr.pockets()`).
- **Aufbau:** `sim.gd` rechnet die Regeln (nur beim Gastgeber), `bots.gd` was die Bots tun, `kopf.gd` was sie wissen, merken, sagen und der Charakter je Familie, `chr.gd`/`veh.gd` Laufen und Fahren,
  `view.gd` mit `puppet.gd`, `veh_view.gd`, `city_view.gd`, `fx.gd` zeigt alles, `hud.gd` und `menu.gd` Anzeigen,
  `net.gd` Mehrspieler (UDP 24870, Suche im WLAN 24871), `link.gd` der umgekehrte Weg (24872): Lässt der Mac des Gastgebers
  niemanden herein, ruft er selbst alle im WLAN an, und das Spiel läuft über diese Leitung.
- **Im Eiswagen:** Ich-Sicht (`main.gd` `_ego_cam`, Hände in `ego.gd`). Wer hinten herumläuft, hat `roof` = Wagen und `lp.y` < 1
  (`Chr.inside()`), Orte und Hindernisse stehen in `veh.gd` (`STATIONS`, `STUFF`). Schüsse gehen nur durch Fenster und offene Türen.
  Vorne steigt man mit E ein (Fahrer, sonst Beifahrer, `Veh.BEI`), hinten geht man durch die Hecktür. Gegnerische Türen sind zu und werden aufgebrochen (`sim.gd`, Ereignis `knack`).
- **Tasten:** Vorgaben und Änderungen in `tasten.gd`, Einstellungsseite in `menu.gd`. Texte im Spiel holen den Tastennamen immer von dort.
- **Nachladen:** Ablauf je Waffe in `nachladen.gd`, Ich-Sicht (`ego.gd`) und Figur (`puppet.gd`) nutzen denselben.
- **Meldungen:** `hud.toast()` nur für Angriff, Tod und verlorenes Viertel, `hud.leise()` für Antworten auf eigene Aktionen. Tipps sind ab Werk aus.
- **Entwicklermodus:** `dev.gd`, im Menü einschaltbar, zu zweit entscheidet der Gastgeber.
- **Eis verkaufen:** `theke.gd` macht das Eis (anschauen, Maustaste halten), nur beim Spieler selbst, erst das fertige Eis geht als Befehl `serve` an `sim.gd`. `eis.gd` zeigt ein Eis in der Hand.
  Platz 1 und 3 im Wagen sind das Fenster, 3 nur für den zweiten Spieler. Trinkgeld, Geduld und besondere Kunden (`ODDS`, mit `vis` steht der Name über der Blase) stehen in `data.gd`. `--test=theke --teil=1`, `2`, `3` und `6` macht Bilder davon, `4` und `5` rechnen die Regeln nach.
- **Kunden als Gegner:** `gaeste.gd` macht aus dem Spion eines Teams, seinen Handlangern und dem Killer richtige Figuren mit eigener Teamnummer (`D.GAST`, `D.KILLER`), damit sie bei keiner Familie mitzählen.
- **Stadt:** `city.gd` baut die runde Insel, `lager_plan.gd` das Lager innen, `karte.gd` die Karten, `quality.gd` die Schärfe.
- **Viertel, Geld, Ablauf:** Viertel sind Leben (`_second` in `sim.gd`, `ERBE`), eroberte Viertel geben Vorteile (`PERKS`), Kämpfen klaut Geld (`rob`), jedes Wagenteil macht das nächste teurer (`cost`),
  Supermärkte haben wenig Kübel (`vorrat`), je Team, das raus ist, bringen Kunden mehr (`hunger`), nach `JAGD` Sekunden steht der Kühllaster auf dem Marktplatz (`bots.gd` `_coolcar`).
  **Bots prüfen:** `tools/bottest.gd -- <seed> <minuten>` misst, ob sie etwas sehen, das sie nicht sehen können, wie schnell sie reagieren und wo sie hängen.
  `tools/matetest.gd` prüft Hilfe für Menschen im Team, `tools/turnier.gd` lässt sie gegen eine ältere Fassung antreten (Anleitung oben in der Datei), `--test=bots --out=<Ordner>` macht Bilder.
  `tools/regeltest.gd` rechnet das nach, `tools/messen.gd -- <seed>` und `tools/geld.gd -- <seed>` messen Verkäufe, Viertel und Geld in ganzen Bot-Runden.
- **Modelle:** `tools/export.py` (Blender als Python-Modul), danach `tools/pack_models.gd`. Nur einzelne: `python3 tools/export.py /tmp/raw p_chili i_tub_mint`, dann `godot --headless --path . -s tools/add_models.gd -- /tmp/raw`. Kunden kommen aus `tools/kunden/` (Entwürfe in `kunden.py`, Team-Spione in `mitte.py`, `bau.py` macht daraus Spielfiguren in /tmp/fig), danach ebenfalls `add_models.gd`; `tools/kundentest.tscn` zeigt alle. Töne: `tools/make_sounds.py`.
- **Prüfen:** `godot --path . -- --test=look --out=<Ordner>` macht Bilder (auch kampf, wagen, laden, rest, je mit 2 am Ende, innen bis innen4, stadt0 bis stadt5, karte),
  `--test=net --role=host` und `--role=client` gleichzeitig prüft den Mehrspieler (mit `--kampf` Schießen, Nachladen, Werfen, Schlagen), `--test=halt` prüft, ob die Verbindung Aussetzer übersteht und sich neu einwählt (Schalter oben in `tools/halttest.gd`), `--test=neu` (allein oder mit den Rollen, `--teil=wagen,dach,klettern,sachen,waffen,wrack,dev,bilder,vorn`) prüft alles aus 3.7, `--test=item` (allein oder mit den Rollen) prüft Kaufen, Finden, Benutzen, Sprinten und das Extraleben, `tools/vorrattest.gd` rechnet Vorräte und Taschen nach, `tools/simtest.gd` lässt Bots ganze Runden spielen.
- **Mac-Fassung:** Einmal je Rechner `python -I tools/mac_uuid.py <Vorlagen>/macos.zip`, dann `godot --headless --path . --export-release Mac build/Eis-Mafia-Mac.zip`. Sie ist nicht bei Apple angemeldet,
  deshalb muss man sie beim ersten Mal in den Systemeinstellungen freigeben.
- **Falle in GDScript:** Steht `if A: if B: ...` in einer Zeile, gehört ein `elif` oder `else` darunter zum inneren `if`. Innere Bedingung dann immer in eine eigene Zeile.

## Schlagzeilen

Jede Runde hat eine Schlagzeile, die eine große Regel ändert. Regeln und Zahlen stehen in `scripts/news.gd`, das Aussehen in `scripts/news_view.gd`, die Zeitung in `scripts/hud.gd` (`_zeitung`). Der Gastgeber wählt sie im Hauptmenü, im Entwicklermodus lässt sie sich mitten in der Runde wechseln. `SCHLAGZEILE=hitze` vor `tools/simtest.gd` oder `tools/geld.gd` spielt Bot-Runden damit, `tools/newsregel.gd` prüft die Regeln, `--test=news --news=hitze` macht Bilder.
