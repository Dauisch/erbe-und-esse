# Balance-Läufe

Start: `godot --headless --path . --script res://tests/balance_run.gd`, danach `python3 tools/balance_charts.py` (braucht matplotlib).
Der Lauf spielt 1836 bis 1880 ohne Spieler und vergleicht mit den echten Einwohnerzahlen von 1880.

![Balance](balance_1836_1880.png)

## Stand 11.12.2026, sechster Lauf (Spieler-Bot, Spiel schwerer)

Köln 93 %, Bonn 115 %, Düsseldorf 90 %, Elberfeld 84 %, Duisburg 93 %, Essen 89 %, Bochum 98 %, Dortmund 110 %, Münster 91 %.

**Spieler-Bot** (`tests/player_bot.gd`): baut jeden Monat den Betrieb mit der besten Rendite, nimmt Kredite, baut aus. Vorher hatte er 1880 rund 160 Mio. Taler, zehnmal so viel wie Haniel: viel zu leicht. Jetzt etwa 18 Mio., knapp vor Haniel (14 Mio.). Ein guter Spieler kann also Platz 1 schaffen, muss sich aber anstrengen.

Geändert:
- **Baukosten ×3** (90 statt 30 Wochen Umsatz). Renditen liegen jetzt bei 10–40 % im Jahr statt 50–190 %. KI-Schwelle dafür 8 % statt 25 %, kleine Besitzer legen 80 % der Gewinne neu an, Firmen schütten 0,3 % statt 1 % pro Woche aus.
- **Haushalt der Familie:** 30 Taler pro Woche plus 0,2 % der Kasse (etwa 10 % im Jahr). Vorher hortete die Familie Geld ohne Kosten.
- **Kreditrahmen:** 30 % statt 50 % vom Wert der Betriebe.
- **Weltmarkt sättigt:** Je mehr ausgeführt wird, desto weniger zahlt er (weiche Grenze statt harter Deckel). Vorher konnte man unbegrenzt Tuch zum vollen Preis ausführen.
- Startkasse der Familie 40.000 (damit der erste Bau ohne Kredit geht). Bayer startet mit 80.000 und 2 Ebenen.
- Handel und Verwaltung: Elberfeld 2,1 %, Dortmund 0,7 %, Duisburg 0,2 % (Ruhrorter Hafen).

Offen: Krupp bleibt klein (historisch 1880 der größte Betrieb), Bayer wächst nach der Gründung kaum.

## Stand 11.12.2026, fünfter Lauf (Politik, Zuwanderung neu)

Köln 92 %, Bonn 107 %, Düsseldorf 96 %, Elberfeld 86 %, Duisburg 95 %, Essen 101 %, Bochum 104 %, Dortmund 91 %, Münster 92 %. Alle Städte liegen zwischen 86 und 107 %.

Neu:
- **Zuwanderer suchen Gewerbe:** Arbeit auf Höfen zieht kaum Leute vom Land an (nur 40 % zählen). Darum wachsen Bonn und Münster nicht mehr zu stark.
- **Abwanderung gleitend:** je weniger Arbeit im Vergleich zum Durchschnitt, desto mehr ziehen weg (vorher harte Grenze bei 80 %).
- **Hütten und Stahlwerke** bauen Investoren nur noch bei Kohle oder Erz (vorher auch in Bonn und Münster).
- **Handel und Verwaltung (hub):** Köln 2,7 %, Düsseldorf 1,7 %, Elberfeld-Barmen 1,6 % (Textilhandel, Verleger, Banken), Dortmund 0,3 % (Bahnknoten). Bochum Kohle 9 → 6.
- **Gesetze** wirken auf Löhne, Einfuhr, Kredite, Investitionen und Wachstum.

## Stand 11.12.2026, vierter Lauf (Firmenkredite, Gründungen)

Köln 93 %, Bonn 127 %, Düsseldorf 96 %, Elberfeld 71 %, Duisburg 110 %, Essen 81 %, Bochum 113 %, Dortmund 68 %, Münster 104 %.

Neu:
- **Firmenkredite:** Firmen leihen bis 20.000 Taler plus die Hälfte ihres Betriebswerts (5 % Zins, Tilgung 10 % der Kasse pro Woche). Krupp wächst jetzt (225 Ebenen 1880).
- **Firmen horten weniger:** Kasse über 1 Mio. wird stärker ausgeschüttet.
- **Gründungen:** Bayer (1863, Elberfeld, Farbenfabrik), Hoesch (1871, Dortmund, Stahlwerk), Thyssen (1871, Duisburg) mit erstem Werk bei Gründung.
- Stahlnachfrage nach Bessemer höher (Schienen, Brücken, Schiffe).

Offen: Dortmund und Essen noch zu klein (Zechen wachsen zu langsam nach 1870), Elberfeld (Bandweberei fehlt), Bonn/Bochum etwas zu groß.

## Stand 10.12.2026, dritter Lauf (Stahl, Maschinen, Färberei, Teerfarben)

| Stadt | 1836 | Simulation 1880 | echt 1880 | Treffer |
| --- | ---: | ---: | ---: | ---: |
| Köln | 70.600 | 142.521 | 144.772 | 98 % |
| Düsseldorf | 24.800 | 85.254 | 95.458 | 89 % |
| Duisburg | 7.010 | 40.703 | 41.249 | 99 % |
| Essen | 5.740 | 48.805 | 56.944 | 86 % |
| Bochum | 3.550 | 33.829 | 33.440 | 101 % |
| Dortmund | 6.690 | 43.065 | 66.544 | 65 % |
| Elberfeld + Barmen | 57.500 | 134.516 | 189.479 | 71 % |
| Bonn | 13.380 | 35.666 | 31.500 | 113 % |
| Münster | 22.600 | 40.981 | 40.434 | 101 % |

Neu in diesem Lauf:
- Güter **Stahl** (Puddeln, ab 1862 Bessemer), **Maschinen**, **Teerfarben** (ab 1863, Bayer) und **gefärbtes Tuch** (Krapp, dann Anilin).
- **Standortfaktor:** Stahl-, Eisen- und Chemiewerke bevorzugen Kohle (`prefers`), gleiche Betriebe ziehen sich an (Ballung bis +60 %).
- Bonn, Münster und Soest haben für Industrie einen Malus (0,75), Münster weniger Verwaltung.

Noch offen:
1. Dortmund (65 %) und Elberfeld (71 %): Hoesch 1871, Union, Bandweberei, Barmer Maschinenbau fehlen noch als eigene Treiber.
2. Krupp wächst nicht (bleibt bei 1 Ebene, zu wenig Kasse). Historisch ab 1850 riesig. Braucht Kredite/Bankensystem oder Staatsaufträge (Kanonen, Schienen).
3. Haniel hortet über 14 Mio. Taler. Firmenkasse braucht eine Obergrenze oder Anlage in Aktien/Banken.
4. Stahlpreis vor 1862 niedrig, weil fast keine Nachfrage nach Puddelstahl.

## Früher: zweiter Lauf

| Stadt | 1836 | Simulation 1880 | echt 1880 | Treffer |
| --- | ---: | ---: | ---: | ---: |
| Köln | 70.600 | 134.197 | 144.772 | 93 % |
| Düsseldorf | 24.800 | 83.736 | 95.458 | 88 % |
| Duisburg | 7.010 | 42.747 | 41.249 | 104 % |
| Essen | 5.740 | 53.148 | 56.944 | 93 % |
| Bochum | 3.550 | 36.225 | 33.440 | 108 % |
| Dortmund | 6.690 | 42.814 | 66.544 | 64 % |
| Elberfeld + Barmen | 57.500 | 107.260 | 189.479 | 57 % |
| Bonn | 13.380 | 50.782 | 31.500 | 161 % |
| Münster | 22.600 | 53.851 | 40.434 | 133 % |

Alle 12 Regionen 1871: Simulation 627.000, historisch etwa 640.000.

Was das Modell jetzt macht:
- **Zuwanderung nach Arbeit:** Vom Land ziehen jedes Jahr etwa 1,5 % zu, vor allem in Städte mit vielen Stellen je Einwohner. Aus Städten mit wenig Arbeit ziehen Leute weg.
- **Dienstleistungen:** Köln, Düsseldorf und Münster haben Stellen für Handel und Verwaltung des ganzen Landes (`hub` in der Karte).
- **Investoren bauen nur, wenn das Gut knapp ist** (Preis mindestens 95 % vom Preisniveau), höchstens ein Betrieb je Gut, Region und Monat. Gewerbe ohne Rohstoff geht dorthin, wo viele Arbeit suchen.
- **Löhne folgen dem Preisniveau**, die Nachfrage reagiert auf Preise.
- **Weltmarkt:** Tuch, Kohle und Eisen können in großen Mengen exportiert werden.
- **Bahnbau ab 1838** braucht Eisen, Kohle und Ziegel. Das treibt die Zechen.
- Zechen: bis zu 6 Ebenen je Punkt Lagerstätte (Essen bis 60 Ebenen, etwa 17.000 Bergleute).

Noch offen:
1. Elberfeld-Barmen wächst zu langsam: Färberei, Bandweberei und Maschinenbau fehlen als eigene Betriebe.
2. Dortmund zu klein: Stahl (Bessemer ab 1862, Hoesch 1871) fehlt noch als Gut.
3. Bonn und Münster zu groß: Landwirtschaft und Universität/Verwaltung sind noch zu grob.
4. Preise liegen bei 60–90 % des Grundpreises (leichte Deflation, ab 1873 auch historisch so).
