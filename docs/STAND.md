# Projektstand „Erbe & Esse“ (kompakt)

Stand 10.12.2026. Diese Datei ist der Einstieg für jede neue Sitzung: erst hier lesen, dann nur die verlinkten Dateien, die man braucht.

## Links
- Repo: https://github.com/Dauisch/erbe-und-esse (privat, Push auf `main` erlaubt)
- Konzept (Claude Doc, sehr lang, nur bei Bedarf lesen): https://claude.ai/artifact/Bn4ATcurwuM8VakdnAbdmp
- Probebild Stadtansicht (Artifact): https://claude.ai/artifact/BYAFE8SQoyWpEKrevosYcV, Quelle `docs/mockup/stadtansicht.html`
- Sicherungen: `/mnt/project-files/code/` (Bundle, ZIP Phase 0, Probebild)

## Arbeitsweise mit Luis
- Deutsch, einfache Sprache, Fachbegriffe kurz erklären (MVP = kleinste spielbare Version, Mockup = Probebild). Code nur auf Nachfrage erklären.
- Nach jeder Aufgabe **ohne Rückfrage** mit dem nächsten geplanten Schritt weitermachen. Luis gibt danach Feedback.
- Commits enden mit `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` und der Session-Zeile.

## Entschieden
- Eigenes Spiel im Stil von Victoria 3 + Manor Lords + Crusader Kings 3, keine Kopie. iPad Pro 11" M4 und PC (RTX 4090), Entwicklung auf Windows, Mac nur für iOS-Build.
- Godot 4.6 + GDScript fest bis zum MVP. Pausierbare Echtzeit, 1 Spieljahr ≈ 4 Minuten. Deterministische Simulation (Mehrspieler später möglich).
- Start 1836, Testgebiet Rhein-Ruhr, erste Rolle Industriellen-Familie, Startort frei (auch Gehöft), Aufstieg Bürger → Kaiser.
- 1–5 baubare Kernstädte + 10–15 ansehbare Städte je Land.
- Grafik: 3D mit wählbarem Pixel-Filter, Standard Pixelgröße 1 (feiner Low-Poly-Look), drehbare Kamera, kein fester Iso-Winkel. Claude baut Modelle per Code, eher detailreich. Sounds: CC0 + selbst erzeugt (z. B. Säge beim Antippen). Musik ab MVP.
- Echte Personen (Krupp, Bismarck …) mit erkennbaren Merkmalen. Schwere Themen ernst darstellen.
- Lokale Spielstände + Dateitransfer, Sync später. Mods offen. Sprachen DE + EN. Papier/Atlas-Stil für Menüs.
- Wirtschaft > Technologie > Krieg. Gewünscht für später: CO2, vererbbare Eigenschaften, eigene Firmen, Staatsinvestitionen, vereinfachte Börse, KI (LLM) für Ereignisse/Gesetze/Diplomatie, optionale taktische Schlachten, Kolonien ehrlich dargestellt.
- Luis hat Claude Pro, **kein API-Konto**. Für KI-Ereignisse ab Phase 3 braucht er ein Anthropic-Console-Konto.

## Roadmap
| Phase | Inhalt | Stand |
|---|---|---|
| 0 | Godot-Gerüst, Datenformat, Repo, Probebild | ✓ fertig |
| 1 | Wirtschaft ohne Grafik, Balance mit Diagrammen | großteils fertig, Rest siehe unten |
| 2 | Prototyp Stadt in Godot: Straßen, Grundstücke, sichtbare Produktion, iPad-Bedienung | offen |
| 3 | MVP „Kohle und Dom“: Karte + Stadt + Dynastie + Wahrzeichen + erste KI-Ereignisse, 1836–1871 in 2 Std. | offen |
| 4 | Ganz Deutschland (~300 Regionen), Zollverein, Bahn, Reichsgründung, Politik, Börse, CO2 | offen |
| 5 | Welt, Handel, Militär, Kolonien, KI-Gespräche | offen |
| 6 | 1.0: Schlachten, Tutorial, Feinschliff, evtl. Stores | offen |
| 7+ | weitere Epochen (Mittelalter, Weltkriege, …) und Kontinente | offen |

MVP-Umfang: 25 Regionen Rheinland/Westfalen, ~25 Güter, 15 Betriebstypen mit 3 Stufen, 1 Kernstadt, 3 ansehbare Städte, 20 Gebäudetypen, 3 Schichten, Dynastie (Oberhaupt, Erbe, Sitz, 3 Eigenschaften), Kölner Dom + 2 eigene Wahrzeichen, 4 Gesetze, 3 Interessengruppen. Kein Krieg.

## Was es gibt (Code)
- `src/sim/simulation.gd`: Wochen-Takt. Preise, Bedarf (elastisch), Löhne = 1,5 × Preisindex, Import 60 % der Lücke, Export mit `export_cap`/`export_share`, Investoren (Firmen + „others“, Kapitalgrenze 300.000), Bauen nur bei Knappheit (Preis ≥ 0,95 × Index, 1 Bau je Gut/Region/Monat, MIN_ROI 0,25), Baukosten = 30 Wochen Umsatz, Upgrades, Schließen bei Verlust, Ausschüttung 1 %/Woche, Baustellen mit Material über 26 Wochen, Techniken nach historischem Jahr mit Zusatznachfrage, Zuwanderung 1,5 %/Jahr nach Beschäftigung, Abwanderung aus Regionen mit wenig Arbeit, Dienstleistungsstellen (`hub`), Kapazität (Boden 1,5 je Punkt, Flöz 6 je Punkt, Fluss 8 Plätze), Regionsbonus, Standortfaktor (`prefers` Kohle, Ballung bis +60 %).
- Daten: 30 Güter, 24 Betriebstypen, 11 Techniken (1838–1865), 12 Regionen mit echten Einwohnern 1836 und 1880, 4 echte Firmen (Haniel, Krupp, Stinnes, Harkort).
- UI: einfacher Bildschirm mit Datum, Tempo, Markt- und Regionstabelle. Speichern/Laden JSON (Format v2).
- Tests: `tests/run_tests.gd`, Balance: `tests/balance_run.gd` + `tools/balance_charts.py`, Ergebnis `docs/balance/README.md`.
- Godot im Container: `/tmp/godot/Godot_v4.6-stable_linux.x86_64` (geht verloren, neu von github.com laden). Vorher `--check-only`, Parse-Fehler lassen Godot hängen. Typen explizit angeben.

## Balance (Lauf 3, 1880 gegen echte Zahlen)
Köln 98 %, Bonn 113 %, Düsseldorf 89 %, Elberfeld 71 %, Duisburg 99 %, Essen 86 %, Bochum 101 %, Dortmund 65 %, Münster 101 %.

## Stadtansicht (Probebild, Regeln gelten für alle Städte)
Regeln in `docs/stadtgenerator.md`, Stile in `docs/baustile.md`. Kurz: nichts überlappt (Belegungsraster), alle Straßen verbunden (Breitensuche ab Markt), radial-konzentrisch statt Raster, Markt + Hauptstraße + Brücke + Mauer (1836) bzw. Ring (1880), innen dicht, außen Gärten, Stilmix mit Varianten, 1880 nicht nur hohe Häuser, Viertel (Arbeiter/Geschäft/Villen) nur wo historisch belegt, reine Büroviertel erst ab 1920er. Brückenkopf-Ort gegenüber (Köln: Deutz mit Festung, Alt St. Heribert, ab 1872 Gasmotorenfabrik). Häuserzahl folgt Einwohnern, Felder weichen nach außen. Testwerkzeuge (nicht im Repo): Node-Harness mit three@0.128, Screenshots mit Playwright.

## Offen und halb geplant (nichts davon vergessen)
**Phase 1 Rest**
1. Dortmund und Elberfeld zu klein: Hoesch 1871/Union als Treiber, Bandweberei, Barmer Maschinenbau.
2. Krupp wächst nicht (Kasse zu klein): Kredite/Banken oder Staatsaufträge (Schienen, Kanonen).
3. Firmen horten Geld (Haniel > 14 Mio.): Obergrenze oder Anlage in Banken/Aktien.
4. Stahlpreis vor 1862 zu niedrig (kaum Puddelstahl-Nachfrage).
5. Atlas-Daten: Fruchtbarkeit und Lagerstätten aus echten Quellen (Bodenkarten, Flözkarten) statt Schätzwerten.
6. Aachen, Soest, Siegen: Einwohner 1880 mit Quellen belegen (`docs/quellen.md`).
7. Leichte Deflation (Preise 60–90 % vom Grundpreis).
8. Spielbare Version nach Phase 1 (Luis will nach jeder Phase etwas Spielbares): Markt-/Regionsbildschirm mit Baubefehlen für den Spieler.
9. MVP-Ziel 25 Regionen statt 12.

**Stadt (Phase 2)**
- Generator von JavaScript-Probebild nach Godot übertragen (`src/city/`).
- Brückenkopf-Orte und feste Bauten je Stadt in die Kartendaten (bisher nur im Probebild fest für Köln/Deutz).
- Viertel je Stadt mit Quelle in die Kartendaten (`data/maps/*.json`), Recherche mit alten Stadtplänen und Fotos.
- Stil-Presets (rheinisch, Hanse, Preußen, Sachsen, Süd, Südwest) und Top-15-Städte im Generator nutzen.
- Luis wollte das Stil-Feedback eventuell noch ergänzen.
- Spieler baut selbst: Straßen, Grundstücke, Touch-Bedienung auf dem iPad.

**Später**
- iPad-Signierung (gratis 7-Tage vs. 99 €/Jahr Apple-Programm): Luis' Antwort offen.
- Englischer Spielname.
- KI-Spielleiter (Claude-Modell, API-Konto nötig).
- Konzept-Doc: Abschnitt „Offene Fragen“ ist teilweise veraltet (die meisten Fragen sind oben entschieden).
