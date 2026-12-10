"""
app_Hydraulics.py – Web-Oberfläche für hydraulics.py (Version 3: Segmente, Höhe, weitere Verluste, Regelventil)
Start im Terminal:   python -m streamlit run app_Hydraulics.py
"""
import copy
import warnings

import pandas as pd
import streamlit as st

import hydraulics as hy

st.set_page_config(page_title="Rohrleitungs-Druckverlust", layout="wide")

st.title("Rohrleitungs-Druckverlust")
st.caption("Darcy-Weisbach / Swamee-Jain · Rohrmaße nach ASME B36.10M · "
           "Formstücke, teilgeöffnete Ventile, Reduzierer, Höhenänderung, weitere Verluste, Regelventil · beliebig viele Segmente")
st.markdown("**Mohammad Amanpour** · Prozessingenieur / Verfahrensingenieur / Projektingenieur im Anlagenbau · "
            "[LinkedIn](https://www.linkedin.com/in/mohammad-amanpour-888905172) · "
            "[GitHub](https://github.com/amanpour1978-del/pipe-pressure-loss)")

# ---------- Vorbelegung: geprüfte Leitung (= Excel B192: 28.630114 m) ----------
DEFAULT_LINE = [
    {"name": "SL-01", "dz_m": 0.0, "nps": "2 1/2", "schedule": "STD", "length_m": 8.0,  "material": "Steel (New)", "reducer_angle": None,
     "fittings": {"90 LR": 2, "Tee Branch": 1, "Gate": 1}, "valve_opening": {}},
    {"name": "SL-02", "dz_m": 0.0, "nps": "3",     "schedule": "STD", "length_m": 15.0, "material": "Steel (Old)", "reducer_angle": 30.0,
     "fittings": {"90 LR": 3, "45": 2, "Gate": 1}, "valve_opening": {}},
    {"name": "SL-03", "dz_m": 0.0, "nps": "4",     "schedule": "STD", "length_m": 25.0, "material": "Steel (Old)", "reducer_angle": 30.0,
     "fittings": {"90 SR": 2, "Tee Run": 1, "Swing Check": 1}, "valve_opening": {}},
    {"name": "SL-04", "dz_m": 0.0, "nps": "6",     "schedule": "STD", "length_m": 40.0, "material": "HDPE",        "reducer_angle": 30.0,
     "fittings": {"90 LR": 4, "Butterfly": 1}, "valve_opening": {"Butterfly": 30}},
    {"name": "SL-05", "dz_m": 0.0, "nps": "2",     "schedule": "STD", "length_m": 5.0,  "material": "Steel (New)", "reducer_angle": 180.0,
     "fittings": {"180": 1, "Union": 2, "Globe": 1}, "valve_opening": {"Globe": 60}},
]

if "line" not in st.session_state:
    st.session_state.line = copy.deepcopy(DEFAULT_LINE)

NPS_LIST = list(dict.fromkeys(r["nps"] for r in hy.PIPES))
FITTINGS = list(hy.FITTING_K)
VALVES = list(hy.VALVE_CHAR)


def seg_label(i, seg):
    """Anzeigename: eigener Name, sonst 'Segment n'."""
    return seg.get("name") or f"Segment {i + 1}"


def schedules_for(nps):
    return list(dict.fromkeys(r["cls"] or r["sch"] for r in hy.PIPES if r["nps"] == nps))


# ---------- Globale Eingaben ----------
st.subheader("Medium und Durchfluss")
c1, c2, c3 = st.columns(3)
q = c1.number_input("Volumenstrom Q [m³/h]", min_value=0.01, value=12.0)
nu = c2.number_input("Kinematische Viskosität ν [cSt]", min_value=0.01, value=1.0)
rho = c3.number_input("Dichte ρ [kg/m³]", min_value=1.0, value=998.0)

# ---------- Segmente ----------
st.subheader("Segmente")
b1, b2, b3 = st.columns([1, 1, 4])
if b1.button("＋ Segment hinzufügen"):
    last = st.session_state.line[-1] if st.session_state.line else DEFAULT_LINE[0]
    st.session_state.line.append({"name": f"SEG-{len(st.session_state.line) + 1:02d}", "nps": last["nps"], "schedule": last["schedule"], "length_m": 10.0,
                                  "material": last["material"], "reducer_angle": None, "dz_m": 0.0,
                                  "fittings": {}, "valve_opening": {}})
if b2.button("↺ Beispiel laden"):
    st.session_state.line = copy.deepcopy(DEFAULT_LINE)
    st.rerun()

for i, seg in enumerate(st.session_state.line):
    # Titel nur aus Nummer + Name: ändert sich NICHT bei Eingaben → Bereich bleibt offen
    with st.expander(f"{i + 1} · {seg_label(i, seg)}", expanded=False):
        n1, n2 = st.columns([1, 3])
        seg["name"] = n1.text_input("Name (max. 20 Zeichen)", value=seg.get("name", ""), max_chars=20,
                                    key=f"name{i}", help="Hinweis: nach Änderung des Namens klappt der Bereich einmal zu.")
        n2.caption(f"{seg['nps']}\" {seg['schedule']} · {seg['length_m']:g} m · Δz {seg.get('dz_m', 0):+g} m · {seg['material']}")
        a, b, c, d = st.columns(4)
        seg["nps"] = a.selectbox("NPS [inch]", NPS_LIST, index=NPS_LIST.index(seg["nps"]), key=f"nps{i}")
        sch = schedules_for(seg["nps"])
        if seg["schedule"] not in sch:
            seg["schedule"] = "STD" if "STD" in sch else sch[0]
        seg["schedule"] = b.selectbox("Schedule / Class", sch, index=sch.index(seg["schedule"]), key=f"sch{i}")
        seg["length_m"] = c.number_input("Länge [m]", min_value=0.0, value=float(seg["length_m"]), key=f"L{i}")
        mats = list(hy.ROUGHNESS_MM)
        seg["material"] = d.selectbox("Werkstoff", mats, index=mats.index(seg["material"]), key=f"mat{i}")
        seg["dz_m"] = st.number_input("Höhenänderung Δz [m] (+ steigt, − fällt)", value=float(seg.get("dz_m", 0.0)),
                                      min_value=-float(seg["length_m"]), max_value=float(seg["length_m"]),
                                      key=f"dz{i}", help="z_Ende − z_Anfang in Strömungsrichtung; |Δz| ≤ Länge")

        if i > 0:
            known = seg["reducer_angle"] is not None
            e, f = st.columns([1, 3])
            known = e.checkbox("Reduzierer-Winkel bekannt", value=known, key=f"rk{i}",
                               help="Nur relevant, wenn sich der Durchmesser zum vorherigen Segment ändert. "
                                    "Ohne Angabe: 30° + 10 % Zuschlag (Annahme).")
            seg["reducer_angle"] = (f.number_input("Kegelwinkel [°] (180 = plötzlich)", min_value=1.0,
                                                   max_value=180.0, value=float(seg["reducer_angle"] or 30.0),
                                                   key=f"ra{i}") if known else None)

        st.markdown("**Formstücke und Armaturen – Anzahl**")
        cols = st.columns(5)
        new_fit = {}
        for j, name in enumerate(FITTINGS):
            n = cols[j % 5].number_input(name, min_value=0, step=1, value=int(seg["fittings"].get(name, 0)),
                                         key=f"f{i}_{name}")
            if n:
                new_fit[name] = n
        seg["fittings"] = new_fit

        present_valves = [v for v in VALVES if v in new_fit and hy.VALVE_CHAR[v] != "Fixed"]
        new_open = {}
        if present_valves:
            st.markdown("**Ventilöffnung [%]** (100 = voll offen)")
            vcols = st.columns(len(present_valves))
            for k, v in enumerate(present_valves):
                pct = vcols[k].slider(f"{v} ({hy.VALVE_CHAR[v]})", 0, 100,
                                      int(seg["valve_opening"].get(v, 100)), key=f"o{i}_{v}")
                if pct < 100:
                    new_open[v] = pct
        seg["valve_opening"] = new_open

        if len(st.session_state.line) > 1 and st.button("Segment löschen", key=f"del{i}"):
            st.session_state.line.pop(i)
            st.rerun()


# ---------- Weitere Verluste (Datenblatt-Werte) ----------
st.subheader("Weitere Verluste")
st.caption("Bauteile mit Δp aus Datenblatt: Filter, Wärmetauscher, Durchflussmesser, Sonderformstücke … "
           "Werte beim aktuellen Durchfluss eintragen. Zeilen mit ＋ hinzufügen, mit dem Papierkorb löschen.")
if "extra" not in st.session_state:
    st.session_state.extra = pd.DataFrame({"Bezeichnung": pd.Series(dtype="str"),
                                           "Δp [bar]": pd.Series(dtype="float")})
extra = st.data_editor(
    st.session_state.extra, num_rows="dynamic", hide_index=True, key="extra_editor", width="stretch",
    column_config={
        "Bezeichnung": st.column_config.TextColumn(max_chars=20, required=True),
        "Δp [bar]": st.column_config.NumberColumn(min_value=0.0, format="%.4f", required=True),
    })
extra = extra.dropna(subset=["Δp [bar]"])
dp_other = float(extra["Δp [bar]"].sum())

# ---------- Regelventil ----------
st.subheader("Regelventil")
cv_on = st.checkbox("Regelventil in der Leitung", value=False)
cv_args = {}
cv_mode = None
if cv_on:
    # Reihenfolge = Priorität der Bibliothek; keine Vorauswahl → keine stille Faustregel
    cv_mode = st.radio("Datengrundlage (bitte wählen)",
                       ["Kv-Wert des Ventils", "Δp aus Datenblatt", "Faustregel (nur Vorauslegung)"],
                       index=None, horizontal=True)
    r1, r2 = st.columns(2)
    if cv_mode is None:
        st.info("Noch keine Datengrundlage gewählt – Regelventil wird nicht mitgerechnet.")
    elif cv_mode.startswith("Kv"):
        cv_args["kv"] = r1.number_input("Kv [m³/h]", min_value=0.01, value=10.0)
        r2.caption("Δp = SG · (Q / Kv)² – nur Flüssigkeit, ohne Kavitation / Choked Flow. Kv = 0,865 · Cv")
    elif cv_mode.startswith("Δp"):
        cv_args["known_dp_bar"] = r1.number_input("Δp laut Datenblatt [bar] (bei diesem Durchfluss)",
                                                  min_value=0.0, value=1.0)
    else:
        cv_args["other_dp_bar"] = dp_other          # weitere Verluste fließen automatisch ein
        r1.caption(f"Δp_dynamisch = Reibung + weitere Verluste ({dp_other:.4f} bar)")
        r2.caption(f"Δp_Ventil = max({hy.CV_FACTOR} · Δp_dynamisch, {hy.CV_MIN_BAR} bar) – Faustregel, nur Vorauslegung")

# ---------- Berechnung ----------
def to_lib(seg):
    """Segment der Oberfläche → Dictionary für hydraulics.py (reducer_angle nur, wenn bekannt)."""
    d = {k: seg[k] for k in ("nps", "schedule", "length_m", "material", "fittings")}
    d["dz_m"] = seg.get("dz_m", 0.0)
    if seg["valve_opening"]:
        d["valve_opening"] = seg["valve_opening"]
    if seg["reducer_angle"] is not None:
        d["reducer_angle"] = seg["reducer_angle"]
    return d


segments = [to_lib(s) for s in st.session_state.line]
with warnings.catch_warnings(record=True) as caught:
    warnings.simplefilter("always")
    rows = hy.line_details(q, nu, segments)
    head = hy.line_head(q, nu, segments)
    cv_active = cv_on and cv_mode is not None
    dp_cv = (hy.control_valve_dp(head["h_friction"], rho, q_m3h=q, **cv_args)
             if cv_active else 0.0)

total = head["h_friction"]                                  # Reibung (Rohr + Formstücke + Reduzierer)
h_stat = head["h_static"]
dp_fric = rho * hy.G * total / 1e5
dp_stat = rho * hy.G * h_stat / 1e5
dp_sum = dp_fric + dp_stat + dp_other + dp_cv

# ---------- Ergebnisse ----------
st.subheader("Ergebnisse")
m1, m2, m3 = st.columns(3)
m1.metric("Reibungsverlust", f"{total:.4f} m · {dp_fric:.4f} bar")
m2.metric("Statische Höhe Σ Δz", f"{h_stat:+.2f} m · {dp_stat:+.4f} bar")
worst = max(rows, key=lambda r: r["h_total"])
wi = rows.index(worst)
m4, m5, m6 = st.columns(3)
m4.metric("Weitere Verluste", f"{dp_other:.4f} bar" if len(extra) else "–")
m5.metric("Regelventil", f"{dp_cv:.4f} bar" if cv_active else "–")
m6.metric("Gesamt-Δp", f"{dp_sum:.4f} bar",
          help="Reibung + statische Höhe + weitere Verluste + Regelventil")
m3.metric("Größter Anteil (Reibung)", f"{seg_label(wi, st.session_state.line[wi])} · {worst['h_total'] / total * 100:.0f} %")

for w in caught:
    st.warning(f"Annahme: {w.message}")
for k, r in enumerate(rows):
    if r["v"] > 3:
        st.error(f"{seg_label(k, st.session_state.line[k])}: Geschwindigkeit {r['v']:.2f} m/s > 3 m/s – größere Nennweite prüfen.")

df = pd.DataFrame([{
    "Nr.": k + 1,
    "Name": seg_label(k, st.session_state.line[k]),
    "NPS": r["nps"],
    "ID [mm]": round(r["d_mm"], 2),
    "v [m/s]": round(r["v"], 3),
    "Rohr [m]": round(r["h_pipe"], 4),
    "Formstücke+Ventile [m]": round(r["h_fit"], 4),
    "Reduzierer [m]": round(r["h_red"], 4),
    "Δz [m]": r.get("h_static", 0),
    "Reibung Summe [m]": round(r["h_total"], 4),
    "Anteil [%]": round(r["h_total"] / total * 100, 1),
} for k, r in enumerate(rows)])
st.dataframe(df, hide_index=True, width="stretch")

st.caption("Vorbelegung = geprüfte 5-Segment-Leitung: Ergebnis 28.630114 m, identisch mit der Excel-Auslegungsmappe "
           "(Zelle B192; Reibung, Δz = 0, ohne Regelventil). Annahmen: inhärente Ventilkennlinien; fehlender Reduzierer-Winkel → 30° + 10 %. "
           "Kein Ersatz für eine geprüfte Auslegung im Projekt.")
