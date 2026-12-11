# Erbe & Esse

Wirtschafts- und Aufbausimulation für PC und iPad (Godot 4.6, GDScript).
Konzept: siehe das Spielkonzept-Dokument im Claude-Projekt.

## Stand

Aktueller Projektstand, Entscheidungen und offene Punkte: [docs/STAND.md](docs/STAND.md).

### Phase 0

- Godot-Projekt mit festem Ordner-Aufbau
- Alle Spielinhalte als Datendateien (`data/`), Texte auf Deutsch und Englisch (`locale/strings.csv`)
- Erste Wirtschaftssimulation ohne Grafik: 12 Regionen Rhein-Ruhr, 26 Güter, 20 Betriebstypen, Preise, Bevölkerung, Wasser
- Einfacher Bildschirm mit Datum, Tempo, Markt- und Regionstabelle
- Speichern/Laden als JSON, Tests ohne Grafik

## Spiel starten (Windows-PC)

1. Godot **4.6** herunterladen: <https://godotengine.org/download/windows/> (die normale Version, nicht ".NET").
2. Die ZIP-Datei entpacken und `Godot_v4.6-stable_win64.exe` starten. Eine Installation ist nicht nötig.
3. Im Projektmanager auf **Importieren** klicken und die Datei `project.godot` aus diesem Ordner wählen.
4. Im Editor oben rechts auf **▶** drücken (oder `F5`).
5. Mit den Pfeil-Knöpfen läuft die Zeit (▶ langsam bis ▶▶▶▶ sehr schnell).

## Tests

```
godot --headless --path . --script res://tests/run_tests.gd
```

Stadtgenerator (keine Überlappung, alle Einwohner untergebracht, deterministisch):

```
godot --headless --path . --script res://tests/city_tests.gd
godot --headless --path . --script res://tests/ai_tests.gd
godot --headless --path . res://tests/city_smoke.tscn
```

Oberfläche (klickt sich durch, baut, nimmt Kredit, speichert, lädt):

```
godot --headless --path . res://tests/ui_smoke.tscn
godot --headless --path . res://tests/long_smoke.tscn      # spielt mit der Oberfläche bis 1881
godot --headless --path . --script res://tests/player_bot.gd  # Spieler-Bot: ist das Ziel erreichbar?
```

Bildschirmfoto ohne Monitor (Linux): `xvfb-run godot --path . --rendering-driver opengl3 res://tools/screenshot.tscn -- res://src/ui/main.tscn /tmp/ui.png`

Prüft: Daten laden, 35 Jahre Simulation ohne Absturz und mit Preisen in den Grenzen,
Baubefehle, Determinismus (wichtig für späteren Mehrspieler) und Speichern/Laden.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `data/core/` | Güter, Betriebe mit Ausbaustufen, Bedarf der Bevölkerung |
| `data/maps/` | Karten (zuerst Rhein-Ruhr) |
| `data/start/` | Startzustände je Epoche (zuerst 1836) |
| `locale/` | Übersetzungen Deutsch/Englisch |
| `src/sim/` | Simulation, reine Logik ohne Grafik |
| `src/autoload/` | `Game`: Zeitsteuerung, Speichern, Befehle |
| `src/ui/` | Oberfläche |
| `src/city/` | Stadtansicht (ab Phase 2) |
| `assets/` | Modelle und Sounds |
| `tests/` | Tests ohne Grafik |

## Regeln für den Code

- Die Simulation (`src/sim/`) kennt keine Grafik. Die Grafik liest nur den Zustand.
- Spieleraktionen laufen nur über `Game.command({...})`. So bleiben Speichern, Wiederholen und Mehrspieler möglich.
- Keine Zufallszahlen ohne festen Seed im Spielzustand.
- Neue Güter, Betriebe oder Regionen kommen in `data/`, nicht in den Code.
- Alle sichtbaren Texte über Schlüssel in `locale/strings.csv`.

Einwohnerzahlen und Fruchtbarkeitswerte in `data/maps/rhein_ruhr.json` sind noch Platzhalter und werden in Phase 1 mit Quellen geprüft.

## Spiel für Windows bauen

Export-Vorlagen für Godot 4.6 einmal installieren (im Editor: Editor → Export-Vorlagen verwalten), dann:

```
godot --headless --path . --export-release "Windows" build/ErbeUndEsse.exe
```

Die .exe enthält alles (Daten eingebettet). Windows warnt beim ersten Start, weil sie nicht signiert ist: „Weitere Informationen“ → „Trotzdem ausführen“.
