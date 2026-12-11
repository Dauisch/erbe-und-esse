# Projektstand „Erbe & Esse“ (kompakt)

Stand 11.12.2026. Diese Datei ist der Einstieg für jede neue Sitzung: erst hier lesen, dann nur die verlinkten Dateien, die man braucht.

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
| 1 | Wirtschaft ohne Grafik, Balance mit Diagrammen | ✓ fertig (Nacht 10./11.12.) |
| 2 | Prototyp Stadt in Godot: Straßen, Grundstücke, sichtbare Produktion, iPad-Bedienung | großteils: Stadt wird gezeigt, Spieler baut noch nicht selbst darin |
| 3 | MVP „Kohle und Dom“: Karte + Stadt + Dynastie + Wahrzeichen + erste KI-Ereignisse, 1836–1871 in 2 Std. | viel schon da (siehe unten), KI-Ereignisse fehlen |
| 4 | Ganz Deutschland (~300 Regionen), Zollverein, Bahn, Reichsgründung, Politik, Börse, CO2 | offen |
| 5 | Welt, Handel, Militär, Kolonien, KI-Gespräche | offen |
| 6 | 1.0: Schlachten, Tutorial, Feinschliff, evtl. Stores | offen |
| 7+ | weitere Epochen (Mittelalter, Weltkriege, …) und Kontinente | offen |

MVP-Umfang: 25 Regionen Rheinland/Westfalen, ~25 Güter, 15 Betriebstypen mit 3 Stufen, 1 Kernstadt, 3 ansehbare Städte, 20 Gebäudetypen, 3 Schichten, Dynastie (Oberhaupt, Erbe, Sitz, 3 Eigenschaften), Kölner Dom + 2 eigene Wahrzeichen, 4 Gesetze, 3 Interessengruppen. Kein Krieg.

## Was es gibt (Stand 11.12.2026 morgens)
**Spiel (`src/ui/main.gd`)**: Startbildschirm mit Ziel, Leiste (Datum, Vermögen, Einkommen, Kredit, Ansehen, Tempo, Politik, Speichern/Laden, Sprache), links Karte + Regionen, Mitte Region mit Betrieben (ausbauen/abreißen), Bauliste mit Rendite, Wahrzeichen, „Stadt ansehen“, rechts Nachrichten, Familie, eigene Betriebe, Kredit, Firmen, Markt. Ereignis-Fenster mit Entscheidungen (Spiel pausiert). Politik-Fenster. Bilanz 1880 mit Rangliste, danach weiterspielen. Automatisch speichern zu jedem Jahreswechsel.
**Simulation (`src/sim/`)**: Wochen-Takt, Preise, elastischer Bedarf, Löhne nach Preisindex, Import/Export (Weltmarkt sättigt weich), Investoren (Firmen + Kleinbesitzer), Baukosten = 90 Wochen Umsatz (Renditen 10–40 %/Jahr), Firmenkredite, Gründungen (Bayer 1863, Hoesch 1871, Thyssen 1871), Spezialitäten (Krupp Stahl, Bayer Farben, Harkort Maschinen), Hütten/Stahlwerke der KI nur bei Kohle oder Erz, Zuwanderung nach Gewerbe-Arbeit (Hofarbeit zählt kaum), gleitende Abwanderung, Handelszentren (`hub`), Techniken, 20 historische Ereignisse 1838–1880 (3 mit Wahl), Dynastie (`dynasty.gd`: Tod, Erbfolge, Heirat, Geburt, 6 Eigenschaften), Haushaltskosten der Familie (30 + 0,2 % der Kasse pro Woche), Kredit (30.000 + 30 % vom Betriebswert, 5 %), Ansehen, 4 Wahrzeichen, 4 Gesetze + 3 Interessengruppen mit Lobby (10 Ansehen + 5.000 Taler).
**Stadt (`src/city/`)**: Generator aus dem Probebild nach Godot übertragen, MultiMesh, Pixel-Filter 1–4, drehbare Kamera, Antippen zeigt Infos. Hängt an der Region: Fluss, Zechen, Fabriken nach Industrie, Bahn, gebaute Wahrzeichen, Größe nach Einwohnern, Stil 1880 ab Spieljahr 1870. Köln mit Dom und Deutz. Bauweise je Landschaft: bergisch (Schiefer: Elberfeld, Siegen), westfälisch (Backstein: Münster, Soest, Dortmund, Bochum, Essen), sonst rheinisch. Jede Stadt eigener Grundriss.
**Daten**: 30 Güter, 24 Betriebstypen, 12 Regionen, 7 echte Firmen, fiktive Familie Hagedorn (Duisburg, Ziegelei, Start 40.000 Taler).
**Tests**: `run_tests.gd`, `city_tests.gd`, `ui_smoke.tscn`, `city_smoke.tscn`, `long_smoke.tscn` (bis 1881 mit Oberfläche), `player_bot.gd` (ist das Ziel erreichbar?), `balance_run.gd` + `tools/balance_charts.py`. Bildschirmfotos: `tools/screenshot.tscn` (siehe README).
**Godot im Container**: `/tmp/godot/Godot_v4.6-stable_linux.x86_64` (geht verloren, neu von github.com laden). Vorher `--check-only`, Parse-Fehler lassen Godot hängen. Typen explizit angeben. Szenen-Tests: Ausgabe nach „SCRIPT ERROR“ durchsuchen. Balance-Lauf mit `--script`, nicht als Szene (hängt sonst).

## Balance (Lauf 6, 1880 gegen echte Zahlen)
Köln 93 %, Bonn 115 %, Düsseldorf 90 %, Elberfeld 84 %, Duisburg 93 %, Essen 89 %, Bochum 98 %, Dortmund 110 %, Münster 91 %. Spieler-Bot 1880: 18 Mio. Taler, knapp vor Haniel (14–17 Mio.). Details `docs/balance/README.md`.

## Stadtansicht (Regeln gelten für alle Städte)
Regeln in `docs/stadtgenerator.md`, Stile in `docs/baustile.md`. Kurz: nichts überlappt (Belegungsraster), alle Straßen verbunden (Breitensuche ab Markt), radial-konzentrisch statt Raster, Markt + Hauptstraße + Brücke + Mauer (1836) bzw. Ring (1880), innen dicht, außen Gärten, Stilmix mit Varianten, 1880 nicht nur hohe Häuser, Viertel nur wo historisch belegt, reine Büroviertel erst ab 1920er. Brückenkopf-Ort gegenüber (Köln: Deutz).

## Offen und halb geplant (nichts davon vergessen)
**Wirtschaft**
1. Krupp wächst jetzt durch zwei historische Ereignisse (Radreifen 1852, Kanonen 1859) auf etwa 200 Ebenen, bleibt aber hinter Haniel. Bayer wächst nach der Gründung kaum (5 Ebenen, Schulden steigen; Teerfarben haben jetzt einen eigenen Weltmarkt, half wenig).
2. Firmen horten Geld (Haniel 2 Mio. Kasse): Anlage in Banken/Aktien (später Börse).
3. Atlas-Daten: Fruchtbarkeit und Lagerstätten aus echten Quellen statt Schätzwerten. Aachen, Soest, Siegen 1880 mit Quellen belegen.
4. Leichte Deflation (Preise 75–90 % vom Grundpreis).
5. MVP-Ziel 25 Regionen statt 12.
6. 3 Bevölkerungsschichten (Arbeiter, Bürger, Oberschicht) fehlen noch.
7. Nur ein eigener Spielstand plus ein automatischer (Jahreswechsel). Mehrere Plätze später.

**Stadt**
- Spieler baut selbst in der Stadt (Knopf „Bauen“): freien Platz antippen → Liste nach Rendite, Bodenpreis bis +50 % am Markt, Standortvorteil Fluss/Bahn je +10 % (`b.site`), eigener Betrieb mit grüner Fahne (`regions[].plots`), geschwungene Zufahrt zur nächsten Straße (Bürgermeister baut sie, noch kostenlos). Haus antippen → Abriss mit Verhandlung: Entschädigung 2.500, Versprechen (1.000 jetzt, −1 Ansehen, nach 1 Jahr 2.000 + 2 Ansehen zurück), räumen (−4 Ansehen); Bauplatz mit Zaun (`regions[].cleared`). Im Rauch (26 m um Fabriken/Zechen/eigene Betriebe) nur billige Mietshäuser. Offen: Straßen selbst zeichnen (Bürgermeister-Rolle), Rollen/Verträge/Zeitung/Wahl, Mieten und Schichten.
- Viertel und feste Bauten je Stadt mit Quelle in die Kartendaten. Befestigung 1836 je Stadt: Mauer (Köln, Aachen, Soest, Dortmund …), Promenade (Münster, Düsseldorf, Bonn), offen (Elberfeld, Bochum).
- Weitere Stil-Presets (Hanse, Preußen, Sachsen, Süd, Südwest).
- Geräusche beim Antippen sind da (selbst erzeugt: Säge, Hammer, Glocke, Wasser, Pfeife, Tür; `tools/make_sounds.py`). Musik und Umgebungsgeräusche fehlen.

**Später**
- KI-Spielleiter (Claude-Modell, Anthropic-Console-Konto nötig).
- iPad-Signierung, englischer Spielname, Konzept-Doc „Offene Fragen“ veraltet.

## Entscheidungen von Luis (11.12.2026)
1. Schwierigkeit bleibt so (Platz 1 nur mit gutem Spiel).
2. Spielzeit: theoretisch bis heute (nicht bei 1880 oder 1914 enden). Bilanz 1880 bleibt als Zwischenstand.
3. Familie und Startort soll der Spieler selbst wählen (Hagedorn/Duisburg nur Vorschlag).
4. Bevölkerungsschichten: sehr umfangreich (Löhne, Unruhen, Wahlrecht).
5. Lobby-Regel (10 Ansehen + 5.000 Taler, 50 % Zustimmung) bleibt erstmal so.
6. Nächster Schritt: Claude wählt den Schritt mit den meisten offenen Fragen, stellt sie und fängt an. Gewählt: **selbst in der Stadt bauen**.
7. iPad-Signierung: Luis überlegt noch.

Aufgaben für Luis: die .exe testen (`/mnt/project-files/code/spiel/`).
KI-Ereignisse: Luis will sein **lokales Qwen-Modell** nutzen statt der Anthropic Console. Plan: das Spiel spricht einen lokalen OpenAI-kompatiblen Server an (Ollama `http://localhost:11434/v1` oder LM Studio `http://localhost:1234/v1`), Adresse und Modell in den Einstellungen. Ohne Server laufen nur die festen Ereignisse. Er nutzt Ollama mit qwen3.8:27b.
**Gebaut (11.12. nachmittags):** Knopf "KI" oben: Adresse, Modell, Häkchen "automatisch etwa zweimal im Jahr", Knopf "Jetzt ein Ereignis schreiben lassen". Code `src/ai/` (ai_events.gd baut die Anfrage und prüft die Antwort: nur treasury/prestige/demand/harvest/export/invest/growth in festen Grenzen; llm_client.gd schickt an `<url>/chat/completions`, Einstellungen in user://ki.cfg). KI-Ereignisse stehen in `state.ai_events` und werden mitgespeichert. Test `tests/ai_tests.gd` (ohne Ollama). Offen: KI-Text nur Deutsch; Qualität mit echtem Qwen prüfen.
## Straßen ziehen (gebaut 11.12. nachmittags)
Knopf "Straße" in der Stadtansicht: Tipp Anfang, Tipp Ende, Tipp wohin die Kurve geht (oder gleich "Gerade bauen"); weiterer Tipp verschiebt die Kurve. Quadratische Kurve, Befehl `road` {region, pts:[ax,az,kx,kz,bx,bz]}, gespeichert in `regions[].roads`, 12 Taler/m, max. 260 m. Wirkung: `road_m` hebt das Wachstum der Region (je 100 m +0,08 %/Jahr, max. +0,4 %); in der Stadt entstehen Häuser entlang der Straße (Art "neu"). Vorläufig zahlt die Familie und "der Bürgermeister baut" – Antrag/Verhandlung mit dem Bürgermeister kommt mit dem Rollen-System.

## Stadtbau und Rollen: Luis' Vorgaben (11.12.2026 mittags)
1. **Rollen:** Bürgermeister baut die Stadt (Straßen, Häuser) nach Bedarf und Zuzug, die KI fragt nach, was gebraucht wird. Ein Familienbetrieb **beantragt beim Bürgermeister** Straßen/Anschlüsse zu seinem Gebäude. Investoren aus dem In- und Ausland bieten **Verträge mit Klauseln** an (Provision). Bürgermeister will Steuern einnehmen und zahlt selbst Steuern an das Staatsoberhaupt; Firma will Gewinn. Eine **Zeitung** zeigt interessante Dinge, um zu investieren muss man sich mit Leuten **treffen**. Bürgermeister kann auch Firmen gründen; ein Firmengründer kann **Bürgermeister gewählt** werden, wenn er beliebt ist (gemeinnützige Investitionen, glückliche Familie, nicht nur Geld).
2. **Wo bauen:** auch in anderen Städten, wenn man Familienmitglieder oder Mitarbeiter hinschickt, um sie zu erkunden. Oder einen Stadtplan malen lassen (Maler beauftragen). Solche kleinen Details sind gewünscht.
3. **Standortvorteile** (Fluss, Bahn, Bodenpreis): ja.
4. **Straßen:** lieber mit Kurven, gerade nur, wenn Kurven zu schwierig sind.
5. **Abriss:** ja, mit **Verhandlung** mit den Bewohnern (Geld zurück oder neues Haus versprechen und halten). So lässt sich das Ansehen schnell wieder aufbauen.
6. **Wohnen und Fabriken:** Neben Fabriken wohnt man ungern, aber Arme müssen damit leben, weil es dort billiger ist. Weiter weg ist es teurer, auch wegen der Wege.

KI: Luis nutzt **Ollama mit qwen3.8:27b** (Adresse `http://localhost:11434/v1`).

