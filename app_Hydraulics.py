"""
app_Hydraulics.py – Web-Oberfläche für hydraulics.py
Start im Terminal:   python -m streamlit run app_Hydraulics.py
"""
import streamlit as st
import hydraulics as hy

st.title("Rohrleitungs-Druckverlust")
st.caption("Darcy-Weisbach / Swamee-Jain · Rohrmaße nach ASME B36.10M")
st.markdown("**Mohammad Amanpour** · Prozessingenieur / Verfahrensingenieur / Projektingenieur im Anlagenbau · [LinkedIn](https://www.linkedin.com/in/mohammad-amanpour-888905172)")

# ---------- Eingaben ----------
col1, col2 = st.columns(2)

with col1:
    q = st.number_input("Volumenstrom Q [m³/h]", min_value=0.01, value=12.0)
    length = st.number_input("Rohrlänge L [m]", min_value=0.0, value=8.0)
    nu = st.number_input("Kinematische Viskosität ν [cSt]", min_value=0.01, value=1.0)
    rho = st.number_input("Dichte ρ [kg/m³]", min_value=1.0, value=998.0)

with col2:
    # nur Werte anbieten, die es in der Tabelle wirklich gibt
    nps_list = list(dict.fromkeys(r["nps"] for r in hy.PIPES))
    nps = st.selectbox("Nennweite NPS [inch]", nps_list, index=nps_list.index("2 1/2"))

    sched_list = [r["cls"] or r["sch"] for r in hy.PIPES if r["nps"] == nps]
    std_index = sched_list.index("STD") if "STD" in sched_list else 0
    schedule = st.selectbox("Schedule / Class", sched_list, index=std_index)

    material = st.selectbox("Werkstoff", list(hy.ROUGHNESS_MM))

# ---------- Berechnung ----------
d_mm = hy.find_id(nps, schedule)
v = hy.velocity(q, d_mm)
re = hy.reynolds_nu(q, d_mm, nu)
f = hy.friction_factor(re, hy.ROUGHNESS_MM[material], d_mm)
h = hy.segment_loss(q, nps, schedule, length, nu, material)
dp_bar = rho * hy.G * h / 1e5          # Pa -> bar

# ---------- Ergebnisse ----------
st.subheader("Ergebnisse")
if v > 3:
    st.warning(f"Hohe Strömungsgeschwindigkeit: {v:.2f} m/s > 3 m/s – größere Nennweite prüfen.")
c1, c2, c3 = st.columns(3)
c1.metric("Innendurchmesser", f"{d_mm:.2f} mm")
c2.metric("Geschwindigkeit", f"{v:.3f} m/s")
c3.metric("Reynolds", f"{re:,.0f}")

c4, c5, c6 = st.columns(3)
c4.metric("Reibungszahl f", f"{f:.5f}")
c5.metric("Druckhöhenverlust", f"{h:.4f} m")
c6.metric("Strömung", "laminar" if re < 2300 else "turbulent")

st.metric("Druckverlust Δp", f"{dp_bar:.4f} bar")
