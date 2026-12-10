# Balance-Läufe

Start: `godot --headless --path . --script res://tests/balance_run.gd`, danach `python3 tools/balance_charts.py` (braucht matplotlib).
Der Lauf spielt 1836 bis 1880 ohne Spieler und vergleicht mit den echten Einwohnerzahlen von 1880.

![Balance](balance_1836_1880.png)

## Stand 10.12.2026, zweiter Lauf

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
