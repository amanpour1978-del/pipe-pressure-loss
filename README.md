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
| Formstücke & Armaturen | 19 K-Werte (Bögen, T-Stücke, Absperr- und Rückschlagventile, Y-Filter) |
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
- Noch nicht enthalten: statische Höhe, NPSH, Pumpenauslegung.
- Kein Ersatz für eine geprüfte Auslegung im Projekt.

## Starten

```bash
python -m pip install -r requirements.txt
python hydraulics.py                         # Tests ausführen
python -m streamlit run app_Hydraulics.py    # Weboberfläche
```

---

## English summary

Python library for frictional pressure loss in pipelines with any number of segments: Darcy-Weisbach
with Swamee-Jain, ASME B36.10M pipe dimensions, 19 fitting/valve K-values, partially open valves
(inherent characteristics), and reducers/expanders (Crane formulas) inserted automatically at
diameter changes. Every result was checked against the validated Excel workbook this project is
based on, plus an independent Hagen-Poiseuille check in the laminar range. Missing data is handled
explicitly: required inputs raise an error, a missing reducer angle triggers a conservative
assumption with a warning, and valves default to fully open.

---

## Autor / Lizenz

**Mohammad Amanpour**
Prozessingenieur / Verfahrensingenieur / Projektingenieur im Anlagenbau
[LinkedIn](https://www.linkedin.com/in/mohammad-amanpour-888905172)

MIT-Lizenz – siehe `LICENSE`.
