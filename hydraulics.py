"""
hydraulics.py – Rohrleitungs-Druckverlust (Darcy-Weisbach / Swamee-Jain)
Referenz/Verifikation: eigene Excel-Auslegungsmappe "Pump_and_Piping_Sizing", Blatt "Suction Line"

Autor:  Mohammad Amanpour
Lizenz: MIT (siehe LICENSE)
"""

# ============ 1. Imports ============
import math
import csv
from pathlib import Path
import warnings

# ============ 2. Konstanten & Daten ============
HERE = Path(__file__).parent          # Ordner, in dem hydraulics.py liegt
G = 9.81                              # m/s²
DEFAULT_REDUCER_ANGLE  = 30     # Grad – wie Excel 'Suction Line' Spalte G
DEFAULT_REDUCER_MARGIN = 1.10   # +10 % auf Reduziererverlust, nur bei Annahme – KEINE Quelle, konservativ
CV_FACTOR  = 0.5    # Regelventil = ½ der übrigen dynamischen Verluste (= ⅓ gesamt) – Faustregel, z. B. Valmet
CV_MIN_BAR = 0.7    # Mindestens 0,7 bar (≈ 10 psi) – Faustregel, z. B. The Chemical Engineer

FITTING_K = {
    # Elbows (ASME B16.9)
    "90 LR":              0.3,    # 90 deg Long Radius (welded)
    "90 SR":              0.4,    # 90 deg Standard/Short Radius
    "45":                 0.2,    # 45 deg
    "180":                0.5,    # 180 deg Return Bend
    # Tees / Cross (ASME B16.9)
    "Tee Run":            0.2,    # Flow through Run
    "Tee Branch":         1.0,    # Flow through Branch
    "Cross Branch":       1.0,    # Cross, Flow through Branch
    # Fittings
    "Union":              0.08,   # Union / Coupling (ASME B16.11)
    # Valves, full open (ASME B16.34)
    "Gate":               0.15,
    "Globe":              10.0,
    "Angle":              2.0,
    "Ball Full Bore":     0.05,
    "Butterfly":          0.4,
    "Plug":               0.4,    # straight-through
    "Diaphragm":          2.3,    # straight-through
    # Check valves (ASME B16.34)
    "Swing Check":        2.0,
    "Lift Check":         10.0,
    "Tilting Disc Check": 1.2,
    # Strainer (manufacturer data)
    "Y-Strainer":         3.0,
    # Entrance / exit (Crane TP-410)
    "Pipe Entrance":      0.5,    # sharp-edged entrance from a vessel
    "Pipe Exit":          1.0,    # exit into a vessel
}
# Nicht enthalten (kein fester K-Wert): Cap, Ball reduced bore, Needle Valve,
# Safety/Relief Valve. Reducer/Expander -> eigene Funktion (Crane TP-410).

ROUGHNESS_MM = {
    "Steel (New)": 0.045,
    "Steel (Old)": 0.3,
    "Copper":      0.0015,
    "PVC":         0.0015,
    "DI / CI":     0.26,
    "HDPE":        0.0015,
}

VALVE_CHAR = {
    "Gate":               "Linear",
    "Globe":              "Equal-Percentage",
    "Angle":              "Equal-Percentage",
    "Ball Full Bore":     "Quick-Opening",
    "Butterfly":          "Quick-Opening",
    "Plug":               "Linear",
    "Diaphragm":          "Linear",
    "Swing Check":        "Fixed",
    "Lift Check":         "Fixed",
    "Tilting Disc Check": "Fixed",
}


def load_pipe_table(path=HERE / "pipe_sizes_b36_10m.csv"):
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    for r in rows:
        for k in ("od_mm", "wall_mm", "id_mm"):
            r[k] = float(r[k])
    return rows


PIPES = load_pipe_table()


# ============ 3. Grundfunktionen ============
def find_id(nps, schedule):
    for r in PIPES:
        if r["nps"] == nps and (r["sch"] == schedule or r["cls"] == schedule):   # nps passt UND (sch passt ODER cls passt)
            return r["id_mm"]
    return None


def velocity(q_m3h, d_mm):
    q = q_m3h / 3600              # m³/s
    d = d_mm / 1000               # m
    a = math.pi * d**2 / 4        # m²
    return q / a                  # m/s


def reynolds_nu(q_m3h, d_mm, nu_cst):
    v  = velocity(q_m3h, d_mm)
    d  = d_mm / 1000              # mm -> m
    nu = nu_cst / 1e6             # cSt -> m²/s
    return v * d / nu


def friction_factor(re, eps_mm, d_mm):
    if re < 2300:
        return 64 / re
    x = (eps_mm / (3.7 * d_mm)) + (5.74 / (re**0.9))     # eps/(3.7*D) + 5.74/Re^0.9
    y = math.log10(x) ** 2                               # (log10 x)²
    return 0.25 / y


# ============ 4. Zusammengesetzte Funktionen ============
def head_loss(q_m3h, d_mm, length_m, nu_cst, eps_mm):
    v  = velocity(q_m3h, d_mm)
    re = reynolds_nu(q_m3h, d_mm, nu_cst)
    f  = friction_factor(re, eps_mm, d_mm)
    d  = d_mm / 1000
    return f * length_m * (v**2) / (2 * G * d)


def head_loss_material(q_m3h, d_mm, length_m, nu_cst, material):
    eps_mm = ROUGHNESS_MM[material]
    return head_loss(q_m3h, d_mm, length_m, nu_cst, eps_mm)


def fitting_loss(fittings, v, valve_opening=None):
    if valve_opening is None:
        valve_opening = {}
    k_sum = 0
    for name, n in fittings.items():
        if name in valve_opening:
            k = k_valve(name, valve_opening[name])
        else:
            k = FITTING_K[name]
        k_sum = k_sum + n * k
    return k_sum * v**2 / (2 * G)


def segment_loss(q_m3h, nps, schedule, length_m, nu_cst, material):
    d_mm = find_id(nps, schedule)
    return head_loss_material(q_m3h, d_mm, length_m, nu_cst, material)


def segment_total(q_m3h, nps, schedule, length_m, nu_cst, material, fittings, valve_opening=None):
    d_mm   = find_id(nps, schedule)
    v      = velocity(q_m3h, d_mm)
    eps_mm = ROUGHNESS_MM[material]
    h_pipe = head_loss(q_m3h, d_mm, length_m, nu_cst, eps_mm)        # Rohr
    h_fit  = fitting_loss(fittings, v, valve_opening)                # Formstücke + Ventile
    return {"h_pipe": h_pipe, "h_fit": h_fit, "h_total": h_pipe + h_fit}


def line_details(q_m3h, nu_cst, segments):
    """Eine Ergebniszeile pro Segment: Rohr, Formstücke, Reduzierer davor, Δz."""
    rows = []
    d_prev = None
    for s in segments:
        r = segment_total(q_m3h, s["nps"], s["schedule"], s["length_m"],
                          nu_cst, s["material"], s["fittings"], s.get("valve_opening"))
        d = find_id(s["nps"], s["schedule"])

        h_red = 0                              # kein Reduzierer vor diesem Segment
        if d_prev is not None and d != d_prev:
            if "reducer_angle" in s:
                h_red = reducer_loss(q_m3h, d_prev, d, s["reducer_angle"])
            else:
                # Kein Winkel angegeben → Annahme 30° mit +10 % Zuschlag, plus Warnung
                h_red = reducer_loss(q_m3h, d_prev, d, DEFAULT_REDUCER_ANGLE) * DEFAULT_REDUCER_MARGIN
                warnings.warn(f"Segment {s['nps']}\": kein Reduzierer-Winkel – "
                              f"{DEFAULT_REDUCER_ANGLE}° angenommen, "
                              f"+{(DEFAULT_REDUCER_MARGIN - 1) * 100:.0f} % Zuschlag")
        rows.append({
            "nps":      s["nps"],
            "d_mm":     d,
            "v":        velocity(q_m3h, d),
            "h_pipe":   r["h_pipe"],
            "h_fit":    r["h_fit"],
            "h_red":    h_red,
            "h_total":  h_red + r["h_total"],     # Reibung: Rohr + Formstücke + Reduzierer
            "h_static": s.get("dz_m", 0),         # Δz dieses Segments; fehlt → 0 (horizontal)
        })
        d_prev = d
    return rows


def line_head(q_m3h, nu_cst, segments):
    """Reibung und statische Höhe getrennt, plus Summe [m]"""
    rows = line_details(q_m3h, nu_cst, segments)
    h_fric = sum(row["h_total"] for row in rows)     # Summe Reibung aller Segmente
    h_stat = sum(row["h_static"] for row in rows)    # Summe Δz aller Segmente
    return {"h_friction": h_fric, "h_static": h_stat, "h_total": h_fric + h_stat}


def line_loss(q_m3h, nu_cst, segments):
    """Reibungsverlust der Leitung [m] = Summe h_total aus line_details (ohne Δz)"""
    return sum(row["h_total"] for row in line_details(q_m3h, nu_cst, segments))


# ============ 5. Reduzierer ============
def reducer_k(d_in_mm, d_out_mm, angle_deg):
    """K-Wert Reduzierer/Erweiterung (Crane, wie Excel 'Suction Line' Spalte K)
    d_in_mm:   Innendurchmesser Eintritt (Strömungsrichtung)
    d_out_mm:  Innendurchmesser Austritt
    angle_deg: Kegelwinkel in Grad, 180 = plötzlich
    K bezogen auf die Geschwindigkeit im kleineren Rohr"""

    s = math.sin(math.radians(angle_deg / 2))

    # Erweiterung
    if d_in_mm <= d_out_mm and angle_deg <= 45:
        return 2.6 * s * (1 - (d_in_mm / d_out_mm)**2) ** 2
    elif d_in_mm <= d_out_mm and angle_deg > 45:
        return (1 - (d_in_mm / d_out_mm)**2) ** 2
    # Verengung
    elif d_in_mm > d_out_mm and angle_deg <= 45:
        return 0.8 * s * (1 - (d_out_mm / d_in_mm)**2)
    else:
        return 0.5 * (s ** 0.5) * (1 - (d_out_mm / d_in_mm)**2)


def reducer_loss(q_m3h, d_in_mm, d_out_mm, angle_deg):
    """Verlusthöhe Reduzierer/Erweiterung [m], Geschwindigkeit im kleineren Rohr"""
    k = reducer_k(d_in_mm, d_out_mm, angle_deg)
    v = velocity(q_m3h, min(d_in_mm, d_out_mm))   # K bezieht sich auf den KLEINEREN Durchmesser
    return k * v**2 / (2 * G)


# ============ 6. Ventile ============
def cv_fraction(characteristic, opening_pct):
    """Relativer Durchfluss h (0–1) bei Öffnung opening_pct [%], inhärente Kennlinie"""
    valve_opening = opening_pct/100
    if characteristic == "Fixed":
        return 1
    elif characteristic == "Linear":
        return max(valve_opening, 0.02)
    elif characteristic == "Quick-Opening":
        return math.sqrt(max(valve_opening, 0.0004))
    elif characteristic == "Equal-Percentage":
        return 50 ** (max(valve_opening, 0.02) - 1)
    raise ValueError(f"Unbekannte Kennlinie: {characteristic}")


def k_valve(name, opening_pct):
    """K-Wert eines teilweise offenen Ventils: K_eff = K / h²"""
    h = cv_fraction(VALVE_CHAR[name], opening_pct)
    return FITTING_K[name] / (h ** 2)


# ============ 7. Regelventil ============
def control_valve_dp_kv(q_m3h, kv, rho):
    """Druckverlust Regelventil aus Kv [bar] – nur Flüssigkeit, ohne Kavitation/Choked Flow."""
    sg = rho / 1000
    return sg * (q_m3h / kv) ** 2


def control_valve_dp(h_friction_m, rho, *, other_dp_bar=0, known_dp_bar=None, kv=None, q_m3h=None):
    """Druckverlust Regelventil [bar]. Priorität: Kv > Datenblatt-Δp > Faustregel (mit Warnung)."""
    if kv is not None:
        if q_m3h is None:
            raise ValueError("Für Kv wird q_m3h benötigt")
        return control_valve_dp_kv(q_m3h, kv, rho)
    if known_dp_bar is not None:
        return known_dp_bar
    dp_dyn = rho * G * h_friction_m / 1e5 + other_dp_bar
    warnings.warn("Regelventil: kein Herstellerwert – Faustregel angenommen")
    return max(CV_FACTOR * dp_dyn, CV_MIN_BAR)


# ============ 8. Tests – nur beim direkten Start ============
if __name__ == "__main__":
    import copy

    # ---------- 8.1 Rohrtabelle ----------
    print(len(PIPES))                                         # 173
    print(PIPES[0])                                           # 1/2", Sch 5, ID 18.0
    print(PIPES[-1])                                          # 24", Sch 160, ID 490.52

    # ---------- 8.2 find_id ----------
    print(find_id("2 1/2", "STD"))                            # 62.68
    print(find_id("2 1/2", "40"))                             # 62.68   (STD = Sch 40 bei 2 1/2")
    print(find_id("12", "STD"))                               # 304.86
    print(find_id("12", "40"))                                # 303.28  (STD ≠ Sch 40 bei 12")
    print(find_id("3", "XYZ"))                                # None

    # ---------- 8.3 Grundfunktionen – Excel 'Suction Line', Segment 1 ----------
    print(round(velocity(12, 62.68), 4))                      # 1.0803     Excel J23
    print(round(reynolds_nu(12, 62.68, 1)))                   # 67711      Excel K23
    print(round(friction_factor(67711.1, 0.045, 62.68), 6))   # 0.022343   Excel L23
    print(round(head_loss(12, 62.68, 8, 1, 0.045), 5))        # 0.16962    Excel M23

    # ---------- 8.4 Werkstoffe ----------
    print(round(head_loss_material(12, 62.68, 8, 1, "Steel (New)"), 5))   # 0.16962
    print(round(head_loss_material(12, 62.68, 8, 1, "Steel (Old)"), 5))   # 0.24048  (größer, da rauer)
    print(f"{head_loss_material(0.05, 62.68, 8, 1, 'PVC'):.4e}")          # 2.9897e-05 (laminar)

    # ---------- 8.5 Laminar: zwei unabhängige Methoden ----------
    q_test, d_test, L_test, nu_test = 0.05, 62.68, 8, 1
    h1 = head_loss(q_test, d_test, L_test, nu_test, 0.0015)           # Darcy-Weisbach (Bibliothek)
    v_lam = velocity(q_test, d_test)
    d_lam = d_test / 1000
    nu_lam = nu_test / 1e6
    h2 = 32 * nu_lam * L_test * v_lam / (G * d_lam**2)                # Hagen-Poiseuille (direkt)
    print(f"{h1:.4e}  {h2:.4e}")                                      # 2.9897e-05  2.9897e-05
    print("OK, Ohne Abweichung" if abs(h1 - h2) < 1e-12 else "ABWEICHUNG")

    # ---------- 8.6 Segment ----------
    print(round(segment_loss(12, "2 1/2", "STD", 8, 1, "Steel (New)"), 5))         # 0.16962
    v = velocity(12, 62.68)
    print(round(fitting_loss({"90 LR": 2, "Tee Branch": 1, "Gate": 1}, v), 5))     # 0.10409
    print(round(fitting_loss({"90 LR": 3, "Gate": 2, "Swing Check": 1,
                              "Y-Strainer": 1}, v), 5))                            # 0.36877
    r = segment_total(12, "2 1/2", "STD", 8, 1, "Steel (New)",
                      {"90 LR": 2, "Tee Branch": 1, "Gate": 1})
    print({k: round(x, 5) for k, x in r.items()})
    # {'h_pipe': 0.16962, 'h_fit': 0.10409, 'h_total': 0.27371}

    # ---------- 8.7 Negativtests (einzeln aktivieren – Fehler stoppt das Skript) ----------
    # print(fitting_loss({"90LR": 2}, v))                        # KeyError: '90LR'        ✓ geprüft
    # print(head_loss_material(12, 62.68, 8, 1, "Steel New"))    # KeyError: 'Steel New'   ✓ geprüft

    # ---------- 8.8 Reduzierer einzeln – Excel 'Suction Line' Zeilen 46–49 ----------
    # 3" STD = 77.92 mm, 2 1/2" STD = 62.68 mm
    print(round(reducer_k(77.92, 62.68, 30), 5),  round(reducer_loss(12, 77.92, 62.68, 30), 6))    # 0.07307  0.004346  Verengung 30°
    print(round(reducer_k(62.68, 77.92, 30), 5),  round(reducer_loss(12, 62.68, 77.92, 30), 6))    # 0.08381  0.004985  Erweiterung 30°
    print(round(reducer_k(62.68, 77.92, 180), 5), round(reducer_loss(12, 62.68, 77.92, 180), 6))   # 0.12455  0.007408  Erweiterung plötzlich
    print(round(reducer_k(77.92, 62.68, 180), 5), round(reducer_loss(12, 77.92, 62.68, 180), 6))   # 0.17646  0.010496  Verengung plötzlich

    # ---------- 8.9 Leitung, 2 Segmente, ohne Winkel ----------
    suction = [
        {"nps": "2 1/2", "schedule": "STD", "length_m": 8,  "material": "Steel (New)",
         "fittings": {"90 LR": 2, "Tee Branch": 1, "Gate": 1}},
        {"nps": "3",     "schedule": "STD", "length_m": 15, "material": "Steel (New)",
         "fittings": {"90 LR": 2, "Gate": 1}},
    ]
    print(round(line_loss(12, 1, suction), 5))
    # 0.40607 + 1 Warnung  (= 0.40059 Rohr+Formstücke + 0.005484 Reduzierer 30° × 1.10)

    # ---------- 8.10 Leitung, 5 Segmente, Schedule-Wechsel, MIT Winkeln ----------
    # Ohne Reduzierer = Excel B192 2.600117 (Testdatei ..._TEST_5_Segmente.xlsx)
    # Reduzierer selbst nur in Python prüfbar (Excel: ein Schedule pro Reduzierer)
    line5 = [
        {"nps": "2 1/2", "schedule": "STD", "length_m": 8,  "material": "Steel (New)",
         "fittings": {"90 LR": 2, "Tee Branch": 1, "Gate": 1}},
        {"nps": "3",     "schedule": "40",  "length_m": 15, "material": "Steel (Old)",
         "reducer_angle": 30,
         "fittings": {"90 LR": 3, "45": 2, "Gate": 1}},
        {"nps": "4",     "schedule": "XS",  "length_m": 25, "material": "Steel (Old)",
         "reducer_angle": 30,
         "fittings": {"90 SR": 2, "Tee Run": 1, "Swing Check": 1}},
        {"nps": "6",     "schedule": "STD", "length_m": 40, "material": "HDPE",
         "reducer_angle": 30,
         "fittings": {"90 LR": 4, "Butterfly": 1}},
        {"nps": "2",     "schedule": "80",  "length_m": 5,  "material": "Steel (New)",
         "reducer_angle": 180,
         "fittings": {"180": 1, "Union": 2, "Globe": 1}},
    ]
    print(round(line_loss(12, 1, line5), 6))      # 2.679983  (= 2.600117 + Reduzierer 0.079867)

    # ---------- 8.11 Dieselbe Leitung OHNE Winkel ----------
    # Zeigt: Annahme 30° + 10 % ist bei plötzlichem 6"→2" ZU KLEIN (0.032 statt 0.070 m)
    line5_alt = copy.deepcopy(line5)
    for seg in line5_alt:
        seg.pop("reducer_angle", None)
    print(round(line_loss(12, 1, line5_alt), 6))  # 2.642707 + 4 Warnungen

    # ---------- 8.12 Leitung, 5 Segmente, alle STD, mit Winkeln – UNABHÄNGIG gegen Excel ----------
    # Testdatei: Pump_and_Piping_Sizing_TEST_5_Segmente_STD_Reduzierer.xlsx, Zelle B192
    std5 = [
        {"nps": "2 1/2", "schedule": "STD", "length_m": 8,  "material": "Steel (New)",
         "fittings": {"90 LR": 2, "Tee Branch": 1, "Gate": 1}},
        {"nps": "3", "schedule": "STD", "length_m": 15, "material": "Steel (Old)",
         "reducer_angle": 30,
         "fittings": {"90 LR": 3, "45": 2, "Gate": 1}},
        {"nps": "4", "schedule": "STD", "length_m": 25, "material": "Steel (Old)",
         "reducer_angle": 30,
         "fittings": {"90 SR": 2, "Tee Run": 1, "Swing Check": 1}},
        {"nps": "6", "schedule": "STD", "length_m": 40, "material": "HDPE",
         "reducer_angle": 30,
         "fittings": {"90 LR": 4, "Butterfly": 1}},
        {"nps": "2", "schedule": "STD", "length_m": 5, "material": "Steel (New)",
         "reducer_angle": 180,
         "fittings": {"180": 1, "Union": 2, "Globe": 1}},
    ]
    print(round(line_loss(12, 1, std5), 6))       # 2.164446  = Excel B192

    # ---------- 8.13 Dieselbe Leitung, Segment 3 ohne Winkel ----------
    std5_ohne = copy.deepcopy(std5)
    del std5_ohne[2]["reducer_angle"]             # Index 2 = 3. Segment (4")
    print(round(line_loss(12, 1, std5_ohne), 6))  # 2.164741 + 1 Warnung (+10 % auf 3"→4")

    # ---------- 8.14 Warnung gezielt prüfen ----------
    # 4" STD → 2" STD, kein reducer_angle → muss genau 1 Warnung geben
    test_w = [
        {"nps": "4", "schedule": "STD", "length_m": 10, "material": "Steel (New)", "fittings": {}},
        {"nps": "2", "schedule": "STD", "length_m": 10, "material": "Steel (New)", "fittings": {}},
    ]
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter("always")
        h_w = line_loss(12, 1, test_w)
    print(round(h_w, 6), len(w), w[0].message)
    # 0.554519  1  Segment 2": kein Reduzierer-Winkel – 30° angenommen, +10 % Zuschlag

    # ---------- 8.15 Ventile teilweise offen – Excel 'Suction Line' Zeilen 38–41 ----------
    print(round(cv_fraction("Linear", 50), 6),           round(k_valve("Gate", 50), 6))          # 0.5       0.6
    print(round(cv_fraction("Fixed", 50), 6),            round(k_valve("Swing Check", 50), 6))   # 1         2.0
    print(round(cv_fraction("Quick-Opening", 30), 6),    round(k_valve("Butterfly", 30), 6))     # 0.547723  1.333333
    print(round(cv_fraction("Equal-Percentage", 60), 6), round(k_valve("Globe", 60), 4))         # 0.209128  228.6525

    # Untergrenzen (Ventil fast/ganz zu) – fängt den 0.04-statt-0.0004-Fehler
    print(round(k_valve("Butterfly", 1), 4))     # 40.0
    print(round(k_valve("Butterfly", 0), 4))     # 1000.0   (√0.0004 = 0.02 → 0.4 / 0.0004)
    print(round(k_valve("Gate", 0), 4))          # 375.0    (0.15 / 0.02²)

    # Negativtest (einzeln aktivieren):
    # print(cv_fraction("Linaer", 50))              # ValueError: Unbekannte Kennlinie: Linaer

    # ---------- 8.16 Leitung mit teilweise offenen Ventilen – Excel B192 ----------
    std5_v = copy.deepcopy(std5)
    std5_v[3]["valve_opening"] = {"Butterfly": 30}
    std5_v[4]["valve_opening"] = {"Globe": 60}
    print(round(line_loss(12, 1, std5_v), 6))     # 28.630114 = Excel B192

    # ---------- 8.17 line_details – Zeilen pro Segment ----------
    for row in line_details(12, 1, std5_v):
        print(row["nps"], row["d_mm"], round(row["v"], 3),
              round(row["h_pipe"], 6), round(row["h_fit"], 6), round(row["h_red"], 6), round(row["h_total"], 6))
    print(round(sum(row["h_total"] for row in line_details(12, 1, std5_v)), 6))     # 28.630114 = Excel B192

    # ---------- 8.18 Höhenänderung ----------
    std5_z = copy.deepcopy(std5)
    for seg, dz in zip(std5_z, [2, 0, 5, -1, 3]):     # steigt, eben, steigt, fällt, steigt
        seg["dz_m"] = dz
    h = line_head(12, 1, std5_z)
    print({k: round(x, 6) for k, x in h.items()})
    # {'h_friction': 2.164446, 'h_static': 9, 'h_total': 11.164446}

    print(round(line_loss(12, 1, std5_z), 6))       # 2.164446 – Reibung unverändert durch Höhe

    # ---------- 8.19 Regelventil ----------
    h = line_head(12, 1, std5_z)
    print(round(control_valve_dp(h["h_friction"], 998), 5))                       # Warnung + 0.7
    h = line_head(12, 1, std5_v)
    print(round(control_valve_dp(h["h_friction"], 998), 5))                       # Warnung + 1.4015
    print(round(control_valve_dp(h["h_friction"], 998, other_dp_bar=0.5), 5))     # Warnung + 1.6515
    print(round(control_valve_dp(h["h_friction"], 998, known_dp_bar=1.2), 5))     # 1.2 – Datenblatt, KEINE Warnung

    print(round(control_valve_dp_kv(12, 10, 998), 5))     # 1.43712
    print(round(control_valve_dp_kv(12, 20, 998), 5))     # 0.35928
    print(round(control_valve_dp(h["h_friction"], 998, kv=10, q_m3h=12, known_dp_bar=1.2), 5))   # 1.43712 – Kv hat Vorrang

    # Negativtests (einzeln aktivieren):
    # print(control_valve_dp(h["h_friction"], 998, kv=10))     # ValueError: Für Kv wird q_m3h benötigt
    # print(control_valve_dp(h["h_friction"], 998, 0.5))       # TypeError – Schutz durch *
