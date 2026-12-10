# Balance-Läufe

Start: `godot --headless --path . --script res://tests/balance_run.gd`, danach `python3 tools/balance_charts.py`.
Der Lauf spielt 1836 bis 1880 ohne Spieler und vergleicht mit den echten Einwohnerzahlen von 1880.

![Balance](balance_1836_1880.png)

## Stand 10.12.2026 (erster Lauf mit Firmen, Zuwanderung und Handel)

Was schon passt:
- Die Ruhrstädte wachsen deutlich (Essen ×5,7, Bochum ×6,9, Dortmund ×4,1), weil Zechen Arbeiter anziehen.
- Techniken verbreiten sich zu ihrem historischen Jahr, Firmen modernisieren und schließen Verlustbetriebe.
- Keine Abstürze, deterministisch, Speichern klappt.

Was noch nicht passt:
1. **Preise fallen auf 25–60 %.** Viele kleine Besitzer bauen gleichzeitig, weil sie nur auf den heutigen Preis schauen. Lösung: geplante Bauten bei der Rendite mitrechnen, Kapital der kleinen Besitzer begrenzen.
2. **Köln und Elberfeld schrumpfen** statt sich zu verdoppeln. Handel, Verwaltung und Textilexport fehlen als Arbeitgeber. Lösung: Dienstleistungs-Arbeitsplätze je Einwohner, größerer Exportmarkt für Tuch, später Eisenbahn.
3. **Die echten Firmen (Haniel, Krupp, Stinnes, Harkort) wachsen kaum**, ihr Startkapital ist zu klein für die neuen Baukosten.
4. Aachen, Soest und Siegen haben noch geschätzte Einwohnerzahlen.
