# Rohrleitungs-Druckverlust / Pipe Pressure Loss (Python)

Hydraulische Berechnung von Rohrleitungen mit mehreren Segmenten – in Python nachgebaut
und gegen eine bestehende, geprüfte Excel-Auslegungsmappe verifiziert.

*Hydraulic calculation of multi-segment pipelines – rebuilt in Python and verified against an
existing, validated Excel sizing workbook. English summary below.*

---

## Funktionen

| Baustein | Methode |
|---|---|
| Geschwindigkeit, Reynolds-Zahl | Kontinuität, kinematische Viskosität |
| Reibungszahl | laminar 64/Re, turbulent Swamee-Jain (explizit) |
| Rohrreibungsverlust | Darcy-Weisbach |
| Rohrmaße | ASME B36.10M, 173 Zeilen (NPS ½" – 24") |
| Rauheit | 6 Werkstoffe |
| Formstücke & Armaturen | 21 K-Werte (Bögen, T-Stücke, Absperr- und Rückschlagventile, Y-Filter,Ein-/Auslauf) |
| Ventile teilweise geöffnet | Kennlinien linear / gleichprozentig / schnellöffnend / fest, K_eff = K / H² |
| Reduzierer / Erweiterungen | Crane-Formeln (Kegelwinkel, β), automatisch bei Durchmesserwechsel |
| Leitung | beliebig viele Segmente (Excel-Vorlage: max. 5) |

## Verifikation

Alle Ergebnisse wurden mit der Excel-Arbeitsmappe verglichen, auf der dieses Projekt basiert
(Blatt „Suction Line“). Die Excel-Datei selbst ist nicht Teil des Repositorys; die Referenzwerte
stehen als Kommentare in den Tests (`hydraulics.py`, Abschnitt 5).

| Prüfung | Ergebnis |
|---|---|
| Einzelsegment (v, Re, f, h_L) | identisch mit Excel |
| Laminarbereich | Darcy-Weisbach = Hagen-Poiseuille (unabhängige Methode) |
| 5 Segmente, verschiedene Größen/Werkstoffe | identisch mit Excel (Abweichung ~1e-15 m) |
| Reduzierer, alle 4 Formelzweige | identisch mit Excel |
| 5 Segmente mit Reduzierern | identisch mit Excel |
| teilweise geöffnete Ventile in der Leitung | identisch mit Excel |
| fehlerhafte Eingaben (Tippfehler) | sofortiger, klarer Fehler statt stillem Falschwert |

## Annahmen und Grenzen

- Fehlt der Kegelwinkel eines Reduzierers, werden **30° angenommen und der Verlust um 10 % erhöht**
  (Ingenieur-Annahme, keine Quelle) – mit Warnung. Bei plötzlichen Übergängen ist diese Annahme
  zu klein; dann den Winkel (180°) angeben.
- Ventilkennlinien sind **inhärente** Kennlinien, keine Einbaukennlinien.
- Exzentrische Reduzierer werden wie konzentrische behandelt.
- Noch nicht enthalten: NPSH, Pumpenauslegung.
- Kein Ersatz für eine geprüfte Auslegung im Projekt.

## Starten

## Datenbank-Anbindung (SQL Server)

Eingaben und Ergebnisse können zusätzlich in einer SQL-Server-Datenbank liegen
(Abschlussprojekt meiner SQL-Weiterbildung, 15 Tabellen, **fiktive Beispieldaten**).
`run_calc.py` liest je Leitung und Betriebsfall die Segmente aus der Sicht
`vwSegmentInput`, rechnet mit `hydraulics.py` und schreibt die Ergebnisse nach
`CalcResult`. Die Streamlit-App ist **nicht** mit der Datenbank verbunden.

```text
SQL Server ── vwSegmentInput ──▶ run_calc.py + hydraulics.py ──▶ CalcResult
     ▲                                                              │
     └──── Trigger löscht veraltete Ergebnisse, wenn sich ein ──────┘
           Segment ändert (Länge, Nennweite, Höhe …)
```

| Datei | Aufgabe |
|---|---|
| `Dev/Main File/01–08_*.sql` | Datenbank, Tabellen, Beispieldaten, Sichten, Funktionen, Prozedur, Trigger – in dieser Reihenfolge ausführen |
| `Dev/Test/*_Test.sql` | Testskripte, nach `08` ausführen; ändernde Tests enden mit `ROLLBACK` |
| `db_input.py` | Verbindung (Windows-Authentifizierung, kein Passwort im Code) und Lesen der Eingaben |
| `calc_from_db.py` | Berechnung je Segment: Rohr, Formstücke, Ventile, Reduzierer, Zusatzverluste, Höhe |
| `run_calc.py` | alle Betriebsfälle rechnen und je Fall in **einer** Transaktion speichern |

Regelventile: Kv aus Kvs und Kennlinie, sonst Datenblatt-Δp, sonst Faustregel
(½ der übrigen dynamischen Verluste der Leitung, mind. 0,7 bar) mit Warnung.

**Verifikation:** Die mit `hydraulics.py` vorab berechneten Beispielergebnisse
werden von `run_calc.py` exakt reproduziert; alle 10 Betriebsfälle (18 Segment-Ergebnisse)
werden gerechnet; Längenänderung → Trigger löscht → Neuberechnung liefert den erwarteten Wert.

**Starten:** SQL Server und „ODBC Driver 18 for SQL Server“ installieren, Skripte `01`–`08`
ausführen, dann

```bash
python -m pip install pyodbc      # nur lokal, nicht in requirements.txt
python run_calc.py
```

`SERVER=localhost` in `db_input.py` bei Bedarf an den eigenen Instanznamen anpassen.

**Grenzen:** Öffnungsgrad je Ventil fest (nicht je Betriebsfall); Zusatzverluste mit festem Δp hängen nicht vom Durchfluss ab; Leitung 200-DSL-002 enthält absichtlich zwei Regelventile in Reihe (Datenblatt-Δp und Faustregel) als Rechenbeispiel; Änderungen an Stammdaten (PipeSize, PipeClass, ComponentType) löschen gespeicherte Ergebnisse nicht – danach run_calc.py erneut ausführen.

## English summary

Python library for frictional pressure loss in pipelines with any number of segments: Darcy-Weisbach
with Swamee-Jain, ASME B36.10M pipe dimensions, 19 fitting/valve K-values, partially open valves
(inherent characteristics), and reducers/expanders (Crane formulas) inserted automatically at
diameter changes. Every result was checked against the validated Excel workbook this project is
based on, plus an independent Hagen-Poiseuille check in the laminar range. Missing data is handled
explicitly: required inputs raise an error, a missing reducer angle triggers a conservative
assumption with a warning, and valves default to fully open.
An optional SQL Server layer (my SQL course final project, fictional data) stores inputs and
results: `run_calc.py` reads each line and operating case from the view `vwSegmentInput`,
calculates with `hydraulics.py` and writes `CalcResult` in one transaction per case; a trigger
deletes results that became outdated when a segment changes. The Streamlit app does not use
the database.

---

## Autor / Lizenz

**Mohammad Amanpour**
Prozessingenieur / Verfahrensingenieur / Projektingenieur im Anlagenbau
[LinkedIn](https://www.linkedin.com/in/mohammad-amanpour-888905172)

MIT-Lizenz – siehe `LICENSE`.
