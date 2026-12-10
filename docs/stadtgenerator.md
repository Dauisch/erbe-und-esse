# Regeln für den Stadtgenerator

Gilt für jede Stadtansicht (Kernstädte, ansehbare Städte, Probebild in `docs/mockup/`).

1. **Nichts überlappt.** Alles, was Fläche braucht, belegt Zellen in einem Belegungsraster (1 Zelle = 1 m × 1 m im Probebild). Gebaut wird nur auf freien Zellen.
2. **Feste Reihenfolge beim Belegen:**
   1. Gelände: Fluss, Ufer, Hänge
   2. Wahrzeichen und bestehende historische Gebäude
   3. Straßen (werden an Hindernissen unterbrochen, nie über Dom oder Fluss)
   4. Bahn, Bahnhof, Hafen
   5. Industrie und Baustellen
   6. Plätze und Brunnen
   7. Wohnhäuser
   8. Felder, Höfe, Wald, Wiesen
3. **Die Gebäudezahl folgt der Einwohnerzahl.** Häuser werden von innen nach außen entlang der Straßen gebaut, bis alle Einwohner wohnen. Kapazität im Probebild: Fachwerkhaus 25, Backsteinhaus 45, Mietskaserne 110.
4. **Reicht der Platz nicht, wächst das Straßennetz** (größerer Radius, neue Querstraßen) und der Versuch beginnt neu.
5. **Felder weichen der Stadt aus.** Sie liegen nur außerhalb des Stadtrands und nur auf freiem Land. Wächst die Stadt, rücken die Felder nach außen. Weit draußen wird es Wald und Wiese.
6. **Industrie und Bahn gehen vor Wohnhäusern und Feldern.** Sie suchen sich den nächsten freien Platz in der Nähe ihres Wunschortes (Spiralsuche), nie auf belegten Zellen.
7. **Innen dichter, außen lockerer.** Ab 1880 entstehen im Kern Mietskasernen, außen Backstein- und Fachwerkhäuser mit Gärten.
8. **Deterministisch.** Gleiche Stadt, gleiches Jahr, gleiche Einwohnerzahl ergeben das gleiche Bild (fester Seed).
9. **Leistung.** Unbewegte Teile werden pro Material zu wenigen Meshes zusammengefasst. Anklickbare Gebäude behalten unsichtbare Klickflächen.
