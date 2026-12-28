# Mars-Spiel: Spielstand und Rahmen für die Planung

Stand: Version 0.1.7, 28.12.2026. Diese Datei erklärt alles, was es bisher gibt, damit man das Spiel in
einem anderen Chat weiterplanen kann.

## Hinweis an den Planungs-Chat

- Du hilfst beim **Entwerfen**: Ablauf, Ziele, Regeln, Geschichte, Gefühl. Code brauchst du nicht zu
  schreiben, programmiert wird das Spiel in einem anderen Chat (Claude Code).
- Der Nutzer ist der Designer und Tester, er kann nicht programmieren. Bitte auf Deutsch, direkt und ehrlich.
- Unterscheide immer zwischen „gibt es schon“ und „Idee“. Was hier nicht als vorhanden steht, gibt es nicht.
- Ganz unten steht, in welcher Form die Ergebnisse zurückkommen sollen.

## Die Vision

Ein 3D-Spiel, in dem man als Astronaut auf dem Mars landet und über fünf Epochen eine Zivilisation aufbaut:

1. Landung (daran arbeiten wir gerade)
2. Außenposten
3. Kolonie
4. Gesellschaft
5. Terraforming

Die Figur ist ein Mensch ohne Alter. Vorbilder: The Planet Crafter, Subnautica, Surviving Mars.
Zielplattform ist später der PC, getestet wird zurzeit auf einem iPad Air 5 im Browser.

## Was man heute im Spiel tun kann

Kurz gesagt: Es gibt eine Demo mit Anfang und Ende, geschätzt rund 20 Minuten. Man dichtet das Loch in der Kapsel ab,
holt die verstreute Fracht, baut damit Strom, Luft und Wasser auf und schläft zum Schluss im ersten Haus auf dem Mars.
Danach kann man sich frei weiter umsehen. **Ob die Demo Spaß macht und wie lange sie wirklich dauert, hat noch
kein Mensch getestet**, durchgespielt hat sie bisher nur ein Programm.

- Teile nehmen, tragen, aufstellen und anschließen
- Gehen, laufen, sprinten, springen, zwischen Ego-Sicht und Sicht von hinten wechseln
- Kapsel und Wohnmodul betreten und verlassen
- Auf Berge steigen, Fußspuren hinterlassen, Aussicht genießen
- Das Spiel speichert nach jedem Schritt von selbst

### Steuerung

| | iPad | PC |
|---|---|---|
| Laufen | Joystick links | W A S D oder Pfeiltasten |
| Umsehen | rechts wischen | Maus |
| Springen | Knopf | Leertaste |
| Sprinten | Knopf | Umschalttaste |
| Kamera wechseln | Knopf | V |
| Benutzen, z. B. Einsteigen | oranger Knopf, erscheint in der Nähe. Steht „halten“ darauf, Finger liegen lassen | E, manchmal halten |

### Bewegung in Zahlen

- Laufen 3,8 m/s, Sprinten 8 m/s, mit einem Teil in den Händen 2,8 m/s, in der Kapsel 2,2 m/s
- Mars-Schwerkraft 3,71 m/s²: rund 1,7 m hohe Sprünge, etwa 2 Sekunden in der Luft
- Hänge bis rund 50 Grad sind begehbar, steilere Stufen halten einen auf
- Kein Fallschaden, keine Ausdauer

## Startszene „Das Leck“

Der Flug war geplant, dann ging etwas schief, und die Kapsel ist halb abgestürzt. In der Szene selbst wird nichts
erklärt: kein Text, keine Stimme, keine Zielanzeige.

- Beginn: schwarzes Bild mit „Tippen zum Starten“, dann wacht man in der Kapsel auf.
- Links in der Wand ist von Anfang an ein Loch, rund 45 cm breit, man sieht den Mars dahinter. Fast genau gegenüber
  hängt ein gelber Kasten mit der Aufschrift „REPARATUR“ und dem Flicken darin.
- Man nimmt den Flicken und setzt ihn auf das Loch. Dort bleibt er kleben, das Ende der Szene.
- 30 Sekunden Zeit. Danach stirbt man, das Bild wird kurz schwarz, und alles beginnt wieder beim Aufwachen.
- Die Luke bleibt zu, bis das Loch dicht ist.

Ablauf der 30 Sekunden: Von Anfang an Alarm, kreisendes rotes Licht, Funken und ein Bildschirm mit fallendem Druck. Ab
10 s springt das Notlicht an, das Rauschen wird lauter. Ab 20 s verschwimmt die Sicht, der Atem wird schwer, und man wird
langsamer. Sitzt der Flicken, quillt Schaum am Rand heraus, sein Licht wird grün, es wird still, und die Lampen gehen an.

## Die Demo nach der Startszene

| | Ziel | Was man tut | Was es bringt |
|---|---|---|---|
| 1 | Strom | zwei Solarflügel und eine Batterie im Umkreis der Kapsel holen, aufstellen, anschließen | das Funkgerät geht |
| 2 | Funk | in der Kapsel das Raumschiff anfunken | Mara schickt die Position der ersten Kiste |
| 3 | Luft | Sauerstoffgerät vom Hügel rechts holen | Tank hält 6 statt 3 Minuten, am Gerät kann man auffüllen |
| 4 | Wasser | Ofen in den Dünen links aufstellen, Sand einfüllen, 38 s warten, Kanister zurücktragen | Wasser |
| 5 | Zuhause | Wohnmodul vom Berg holen, die Markierung führt links herum hinauf, dann aufblasen | Haus mit Innenraum |
| 6 | Nacht | ins Bett legen | Nacht, letzter Funkspruch, Abspann |

- **Luft:** Draußen wird sie weniger, Sprinten verbraucht doppelt. In Räumen füllt sie sich in 2 Sekunden. Ab 60 s
  piept es, ab 25 s wird die Sicht trüb. Ist sie leer, wacht man in der Kapsel auf, das Teil bleibt draußen liegen.
- **Tragen:** immer nur ein Teil, ohne Sprint. Geht man damit in einen Raum, bleibt es vor der Tür liegen. Die Plätze zum
  Aufstellen sind vorgegeben, ein Fähnchen zeigt sie.
- **Anzeigen:** oben das Ziel, unten die Luft, dazu eine Markierung mit Entfernung.
- **Geschichte:** Mara spricht vom Raumschiff Aurora aus über Funk, nur als Text. Ein Trümmerteil hat die Kapsel beim
  Abstieg getroffen, die Fracht ist vorher abgesprungen. Die anderen können erst in 40 Tagen landen. Alle Texte
  stehen in `scripts/radio.gd` und sind ein erster Entwurf.
- **Spielzeit:** Das Programm brauchte 11 Minuten, immer im Sprint und ohne sich umzusehen. 20 Minuten sind geschätzt.

## Die Welt

Die Karte ist ein **echter Ort**: 1 x 1 km am Fuß des Mount Sharp im Gale-Krater, wo auch der Rover Curiosity
fährt. Höhen, Farben und die Berge am Horizont stammen aus Daten von Raumsonden. Feinheiten wie Risse, Kiesel und
Felsen sind ergänzt.

Richtungen vom Start aus gesehen, Entfernungen als echter Laufweg:

| Ort | Wo | Laufzeit einfach | Besonderheit |
|---|---|---|---|
| Kapsel | gleich vorne rechts | wenige Sekunden | Lichtstrahl zeigt sie aus der Ferne |
| Hügel rechts | rechts | 55 s | 45 m hoch, Blick auf die Kapsel |
| Dünen | links | 90 s | dunkler Sand, flacher Weg |
| Berg | vorne, etwas links | 93 s bis zum Rand oben | dort 98 m hoch, Gipfel 107 m, höchster Punkt der Karte |
| Tiefes Tal | hinten rechts | nicht gemessen | bis 100 m unter dem Start, noch ungenutzt |

- Auf den Berg geht es geradeaus nicht, dort ist eine Stufe zu steil. Links herum kommt man hoch.
- Kleine Karte: Von der Mitte bis zum Rand sind es im Lauf gut 2 Minuten. Die Berge dahinter sind nur
  Kulisse, dort kommt man nicht hin.
- Vom Start aus sieht man nur etwa ein Viertel der Karte, der Rest liegt hinter Hügeln.
- Boden: rissige Felsplatten, Kies, wenig Sand. Felsen von Kieseln bis rund 2 m Höhe, größere halten einen auf.
- Himmel: staubig-beige, um die tiefe Sonne bläulich, dünne Wolken, Dunst in der Ferne.
- **Die Sonne steht fest.** Es gibt keinen Tag und keine Nacht, kein Wetter und keinen Sandsturm.

## Astronaut

Weißer Anzug mit harten Schalen, dunkler Stoff, orange Akzente, goldenes Visier, leuchtende Anzeigen auf Brust,
Arm und Rucksack. Die Anzeigen sind Deko. Bewegungen beruhen auf Aufnahmen echter Menschen, die Füße passen sich
an Hänge an. Er wirbelt Staub auf und hinterlässt Fußspuren (die letzten 300 bleiben). Er trägt Teile mit beiden
Händen vor sich.

## Landekapsel

- **Außen:** rund 6 m hoch, vier Beine, Leiter, Goldfolie, Düsen, Antenne mit Blinklicht. Selbst gebaut, gleicher
  Stil wie der Astronaut.
- **Innen:** runder Raum mit 4 m Durchmesser, ein Stück größer, als er von außen aussieht. Luke, zwei Fenster mit
  Blick auf das echte Gelände, zwei Pulte mit Bildschirmen, Sitze mit Gurten, Schränke, Schläuche,
  Sauerstoffflaschen, Feuerlöscher, eine kleine Pflanze. Benutzen kann man Luke, Funkgerät und in der Startszene
  Kasten und Loch, **alles andere ist Deko**. Innen gilt immer die Ego-Sicht.
- Schäden innen: abgerissene Wandplatte, lose Kabel, Sprünge im Fenster, das Loch mit dem Flicken. Außen steht sie heil da.

## Wohnmodul

Aufblasbares Haus rund 30 m neben der Kapsel, rund 7 m Durchmesser. Innen warm eingerichtet: Bett, Tisch, Pflanzenregal,
Wassertank, Sauerstoffgerät, Bücher, Gitarre, Lichterkette. Benutzen kann man nur Tür und Bett.

## Was es noch nicht gibt

Inventar, freies Bauen, Rohstoffe, andere Menschen zum Treffen, Fahrzeuge, Hunger, Menüs und Einstellungen, Tag und
Nacht draußen, gesprochene Stimmen, Schäden außen, Landeanflug.

## Offene Entscheidungen

1. Macht der Ablauf Strom, Luft, Wasser, Zuhause Spaß, oder sind es zu viele Botengänge?
2. Ist die Luft zu knapp, zu großzügig oder genau richtig?
3. Was macht die Wege spannender als reines Hin- und Hertragen?
4. Passen Mara, die Aurora und die 40 Tage zur Geschichte?
5. Was passiert in Epoche 2, und was muss Epoche 1 dafür vorbereiten?

## Grenzen, die man beim Planen kennen sollte

- **Leistung:** Das Spiel läuft im Browser auf dem iPad. Wenige, gut gemachte Objekte sind besser als viele. Bis
  0.0.6 waren es stabile 60 Bilder pro Sekunde, seit 0.1.2 fehlen Messwerte.
- **Teuer:** Tag und Nacht (Licht und Schatten sind fest eingerechnet), eine größere Karte, viele bewegte Figuren,
  freies Bauen am Hang.
- **Mittel:** ein neues Gebäude mit Innenraum, Fahrzeuge.
- **Günstig:** neue Ziele, Texte und Funksprüche, einzelne Geräte, Anzeigen, Regeln und Zahlenwerte.
- Alles muss mit Touch **und** mit Tastatur und Maus funktionieren.
- Gebaut wird in kleinen Schritten, jeder davon einzeln testbar.
- Keine NASA-Logos und keine fremden Marken.

## So sollen die Ergebnisse zurückkommen

Bitte am Ende eine kurze Zusammenfassung in dieser Form, die der Nutzer in den Programmier-Chat kopiert:

1. **Entscheidungen** zu den offenen Punkten oben
2. **Ablauf der Epoche** als nummerierte Liste: Was tut man, wo, was bekommt man dafür?
3. **Regeln mit Zahlen**, z. B. wie lange die Luft reicht
4. **Texte**, z. B. Funksprüche im Wortlaut
5. **Was ausdrücklich nicht** gebaut werden soll
6. **Reihenfolge**, was zuerst getestet werden soll
