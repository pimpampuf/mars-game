# Mars-Spiel: Spielstand und Rahmen für die Planung

Stand: Version 0.1.6, 24.12.2026. Diese Datei erklärt alles, was es bisher gibt, damit man das Spiel in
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

Kurz gesagt: Man wacht in der beschädigten Kapsel auf und dichtet ein Loch ab (Startszene, siehe unten). Danach läuft
man frei über einen Quadratkilometer echten Mars und kann in die Kapsel ein- und aussteigen. **Draußen gibt es noch
kein Ziel, keine Aufgabe und keine Gefahr, und das ganze Spiel hat noch keinen Ton.**

- In der Startszene den Flicken nehmen und auf das Loch setzen
- Gehen, laufen, sprinten, springen
- Zwischen Ego-Sicht und Sicht von hinten wechseln
- Zur Leiter der Kapsel gehen, einsteigen, sich innen umsehen, wieder aussteigen
- Auf Berge steigen, Fußspuren hinterlassen, Aussicht genießen

### Steuerung

| | iPad | PC |
|---|---|---|
| Laufen | Joystick links | W A S D oder Pfeiltasten |
| Umsehen | rechts wischen | Maus |
| Springen | Knopf | Leertaste |
| Sprinten | Knopf | Umschalttaste |
| Kamera wechseln | Knopf | V |
| Benutzen, z. B. Einsteigen | oranger Knopf, erscheint in der Nähe | E |

### Bewegung in Zahlen

- Laufen 3,8 m/s, Sprinten 8 m/s, in der Kapsel 2,2 m/s
- Mars-Schwerkraft 3,71 m/s²: rund 1,7 m hohe Sprünge, etwa 2 Sekunden in der Luft
- Hänge bis rund 50 Grad sind begehbar, steilere Stufen halten einen auf
- Kein Fallschaden, keine Ausdauer

## Startszene „Das Leck“

Beschlossen und in drei Schritten im Bau. Der Flug war geplant, dann ging etwas schief, und die Kapsel ist halb
abgestürzt. Das Spiel erklärt das nicht: kein Text, keine Stimme, keine Zielanzeige.

- Beginn: schwarzes Bild mit „Tippen zum Starten“, dann wacht man in der Kapsel auf.
- Links in der Wand ist von Anfang an ein Loch, rund 45 cm breit, man sieht den Mars dahinter. Fast genau gegenüber
  hängt ein gelber Kasten mit der Aufschrift „REPARATUR“ und dem Flicken darin.
- Man nimmt den Flicken und setzt ihn auf das Loch. Dort bleibt er kleben, das Ende der Szene.
- 30 Sekunden Zeit. Danach stirbt man, das Bild wird kurz schwarz, und alles beginnt wieder beim Aufwachen.
- Die Luke bleibt zu, bis das Loch dicht ist.

| Schritt | Inhalt | Stand |
|---|---|---|
| 0.1.6 | Loch, Kasten, Flicken und Zeit | gebaut, der Nutzer testet |
| 0.1.7 | Warnlicht, flackernde Bildschirme, Druckanzeige, Sonnenstrahl, trübe Sicht, langsamer werden | geplant |
| 0.1.8 | Alarm, Zischen, Rauschen, Atem | geplant |

Phasen ab 0.1.7: 0 bis 10 s Alarm und rotes Licht, 10 bis 20 s Notsystem, 20 bis 30 s verschwommene Sicht und langsamer.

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
an Hänge an. Er wirbelt Staub auf und hinterlässt Fußspuren (die letzten 300 bleiben). In die Hand nehmen
kann er bisher nur den Flicken in der Startszene.

## Landekapsel

- **Außen:** rund 6 m hoch, vier Beine, Leiter, Goldfolie, Düsen, Antenne mit Blinklicht. Selbst gebaut, gleicher
  Stil wie der Astronaut.
- **Innen:** runder Raum mit 4 m Durchmesser, ein Stück größer, als er von außen aussieht. Luke, zwei Fenster mit
  Blick auf das echte Gelände, zwei Pulte mit Bildschirmen, Sitze mit Gurten, Schränke, Schläuche,
  Sauerstoffflaschen, Feuerlöscher, eine kleine Pflanze. Benutzen kann man nur die Luke und in der Startszene Kasten
  und Loch, **alles andere ist Deko**. Innen gilt immer die Ego-Sicht.
- Bis auf das Loch sieht man der Kapsel den Absturz nicht an, außen steht sie heil da.

## Was es noch nicht gibt

Ziele nach der Startszene, Sauerstoff oder andere Werte, Gefahr draußen, Inventar, Bauen, Rohstoffe, andere
Menschen, Fahrzeuge, Menüs, Speichern, Ton, Tag und Nacht, Landeanflug.

## Vorschlag für Epoche 1 (noch nicht beschlossen, darf geändert werden)

**Idee:** Man landet allein, die Fracht liegt verstreut. Man geht zu einer Kiste, trägt das Teil zur Kapsel und
stellt es auf. Jedes Teil macht den nächsten Weg möglich.

| | Ziel | Wo | Was es bringt |
|---|---|---|---|
| 1 | Strom | neben der Kapsel | Solaranlage, der Funk zeigt die Kisten |
| 2 | Luft | Hügel rechts | Gerät macht Sauerstoff aus der Marsluft, Tank hält 6 statt 3 Minuten |
| 3 | Wasser | Dünen links | Ofen holt Wasser aus dem Sand |
| 4 | Zuhause | auf dem Berg | Wohnmodul |

- **Sterben:** nicht endgültig. Ohne Luft wird man ohnmächtig und wacht in der Kapsel auf, das getragene Teil
  bleibt draußen liegen.
- **Ende der Epoche:** Das Wohnmodul steht, man verbringt die erste Nacht darin.
- **Tragen:** immer nur ein Teil in den Händen, langsamer (2,8 m/s) und ohne Sprint. Sprinten verbraucht doppelt
  Luft.
- **Hin und mit Teil zurück:** Hügel 123 s, Berg 206 s, Dünen 212 s. Mit 3 Minuten Luft geht also nur der Hügel.
- **Geschätzte Spielzeit:** 20 bis 30 Minuten, davon rund 9 Minuten reiner Weg.
- **Schwachpunkt:** Im Kern sind das vier Botengänge. Ob die knappe Luft das spannend macht, muss ein Test zeigen.

Geplante Reihenfolge nach der Startszene: Tragen und Solaranlage, dann Luft und erste Kiste (danach prüfen, ob es Spaß
macht), Funksprüche und Speichern, Wasser, Wohnmodul, Ton draußen, Landeanflug.

## Offene Entscheidungen

1. Passt der Ablauf Strom, Luft, Wasser, Zuhause, oder soll es etwas anderes sein?
2. Wie hart soll es draußen sein? Ohnmacht, echter Tod oder ganz ohne Gefahr? In der Startszene stirbt man und
   beginnt neu.
3. Womit endet Epoche 1?
4. Was macht die Wege spannender als reines Hin- und Hertragen?
5. Wie geht die Geschichte nach dem Leck weiter? Warum ist man allein, wer meldet sich über Funk?
6. Was passiert in Epoche 2, und was muss Epoche 1 dafür vorbereiten?

## Grenzen, die man beim Planen kennen sollte

- **Leistung:** Das Spiel läuft im Browser auf dem iPad. Wenige, gut gemachte Objekte sind besser als viele. Bis
  0.0.6 waren es stabile 60 Bilder pro Sekunde, seit 0.1.2 fehlen Messwerte.
- **Teuer:** Tag und Nacht (Licht und Schatten sind fest eingerechnet), eine größere Karte, viele bewegte Figuren,
  freies Bauen am Hang.
- **Mittel:** ein neues Gebäude mit Innenraum, Fahrzeuge, Speichern.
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
