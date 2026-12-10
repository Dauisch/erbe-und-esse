# Regeln für den Stadtgenerator

Gilt für jede Stadtansicht (Kernstädte, ansehbare Städte, Probebild in `docs/mockup/`).
Im Spiel: `src/city/city_layout.gd` (Logik, getestet mit `tests/city_tests.gd`), `src/city/city_view.gd` (3D-Modelle), `src/city/city_scene.gd` (Kamera, Pixel-Filter, Antippen).
Vorbild sind echte Stadtpläne des 18./19. Jh. (Köln 1836 mit Schiffbrücke, Köln-Neustadt nach Stübben-Plan 1880, Düsseldorf, Elberfeld).

## Harte Regeln
1. **Nichts überlappt.** Belegungsraster 1 m × 1 m (0 frei, 1 belegt, 2 Straße). Gedrehte Gebäude prüfen jede Zelle, deren Mitte im Rechteck liegt. Der Test-Harness zählt Konflikte, Soll = 0.
2. **Alle Straßen sind verbunden.** Nach dem Bauen läuft eine Breitensuche ab dem Marktplatz. Straßenstücke, die nicht erreicht werden, fallen weg.
3. **Keine Raster-Vierecke.** Das Netz ist radial-konzentrisch wie in gewachsenen Städten, mit leichtem Zufallsknick (fester Seed).
4. **Gebäudezahl folgt der Einwohnerzahl.** Reicht der Platz nicht, wächst der Stadtradius (×1,15, bis zu 7 Versuche).
5. **Deterministisch** und **Leistung** wie bisher (Meshes je Material zusammengefasst, unsichtbare Klickflächen).

## Reihenfolge beim Belegen
Fluss und Ufer → Wahrzeichen (Dom) → Hafen, Sägewerk → Straßennetz → Brücke → Mauer bzw. Ring → Bahn und Industrie → Markt, Rathaus, Markthalle, Warenhaus → Wohnhäuser → Felder, Wald.

## Straßennetz
| Teil | Breite | Regel |
|---|---|---|
| Marktplatz | 12 | Mitte der Altstadt, nahe Fluss und Dom |
| Brückenstraße | 5 | vom Markt zur Brücke über den Fluss |
| Uferstraße | 3 | entlang des Flusses, mit Fuhrwerken |
| Hauptstraße | 5 | eine Ausfallstraße, mit Laternen |
| Ausfallstraßen | 3,6 | 5 Richtungen, führen zu den Toren |
| Nebenstraßen | 3,6 | erst ab 24 m vom Markt (sonst zu eng) |
| Gassen | 2,4 | Bögen alle 13 m innerhalb der Mauer |
| Mauer (1836) / Ring (1880) | 3 / 8 | Ring = Boulevard mit Bäumen auf der alten Mauerlinie |
| Außenbögen | 3,4 | alle 26 m, Vorstadt bzw. Neustadt |

Größe: Altstadtradius = 44–88 m je nach Einwohnern. 1880 kommen weitere Ausfallstraßen in der Neustadt dazu.

## Brückenkopf-Ort auf der anderen Flussseite
Wo es ihn historisch gab, entsteht gegenüber am Brückenende ein eigener kleiner Ort mit eigener Hauptstraße, Uferstraße und Querstraßen (eigenes, zusammenhängendes Netz ab der Brücke).
- Größe: 1836 etwa 7 %, 1880 etwa 14 % der Hauptstadt (Deutz: ca. 4.000 bzw. 15.000 Einwohner).
- 1836 Kleinstadt: Fachwerk, an der Hauptstraße einige Bürgerhäuser. 1880: Gründerzeit- und Geschäftshäuser an der Hauptstraße, sonst Backstein, Mietshäuser, ältere Fachwerkhäuser.
- Feste Bauten je Stadt aus den Kartendaten. Köln/Deutz: Alt St. Heribert am Ufer, Festung Deutz (preußisch, ab 1816), ab 1872 Gasmotorenfabrik Deutz (Otto und Langen).
- Weitere Beispiele: Mainz/Kastel, Koblenz/Ehrenbreitstein, Düsseldorf/Oberkassel (erst ab 1898 mit Brücke).

## Dichte
- **Innen (Altstadt):** Häuser 3,4–5 m breit, Lücke 0,3–0,8 m, kleiner Hof, kein Dachüberstand, 55 % traufständig/giebelständig gemischt.
- **Außen:** Lücke 1,8–4,2 m, Gärten 4 m.
- **Villen:** 8–10 m, Lücke 4–7 m, große Gärten mit Zaun und Bäumen.

## Stilmix
Ein Stil-Preset (z. B. rheinisch) legt nur fest, was die **meisten** Häuser sind. Jedes Haus variiert Farbe, Dachrichtung, Höhe und Typ. 1836 innen: 45 % Bürgerhaus, sonst Fachwerk. 1880 entstehen nicht nur hohe Häuser: außen bleiben kleinere Stadthäuser, Fachwerk und Backstein.

## Viertel (nur wo historisch belegt)
Ab 1880 bekommt die Neustadt Viertel nach Himmelsrichtung, abhängig von Bahn und Industrie:
- **Arbeiterviertel** nahe Industrie und Bahn: bis 60 % Mietskasernen. Belegt z. B. Berliner Mietskasernengürtel (Hobrecht-Plan 1862), Köln-Ehrenfeld/Nippes, Ruhrgebiet mit Zechensiedlungen.
- **Geschäftsviertel** am Bahnhof: Gründerzeit- und Geschäftshäuser. Belegt z. B. Köln Ringe, Düsseldorf Königsallee.
- **Villenviertel** auf der windzugewandten Westseite, weg vom Rauch: Belegt z. B. Köln-Marienburg (ab ca. 1900), Essen Bredeney, Düsseldorf Zoo-Viertel.
- **Reine Büroviertel** gibt es erst später (Hamburger Kontorhausviertel ab 1920er). 1880 also nicht.
Welche Stadt welche Viertel hat, kommt später in die Kartendaten (`data/maps/*.json`), je Stadt mit Quelle.
