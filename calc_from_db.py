import pyodbc
import hydraulics as h
from db_input import CONN_STR, load_segments


def head_from_bar(dp_bar, rho):
    """Pressure loss [bar] -> head [m]"""
    return dp_bar * 1e5 / (rho * h.G)


def calc_segments(segments):
    """One result dict per segment, columns as in dbo.CalcResult."""
    results = []
    pending = []          # control valves without Kvs / datasheet dp -> rule of thumb after the loop
    d_prev = None
    for s in segments:
        q   = float(s["FlowM3h"])
        rho = float(s["DensityKgM3"])
        nu  = float(s["ViscosityCst"])
        d   = float(s["InnerDiameterMm"])
        eps = float(s["RoughnessMm"])

        v  = h.velocity(q, d)
        re = h.reynolds_nu(q, d, nu)
        f  = h.friction_factor(re, eps, d)
        h_pipe = h.head_loss(q, d, float(s["LengthM"]), nu, eps)

        # fittings: K values from FITTING_K by name
        fittings = {x["name"]: x["quantity"] for x in s["Fittings"]}
        h_fit = h.fitting_loss(fittings, v) if fittings else 0.0

        # valves: manual by K (with opening), control valve by Kv or datasheet dp
        h_valve = 0.0
        for vl in s["Valves"]:
            if vl["is_control_valve"]:
                if vl["kvs"] is not None:
                    kv = vl["kvs"] * h.cv_fraction(vl["characteristic"], vl["opening_pct"])
                    dp = h.control_valve_dp_kv(q, kv, rho)
                elif vl["datasheet_dp_bar"] is not None:
                    dp = vl["datasheet_dp_bar"]
                else:
                    pending.append((len(results), vl["tag"], rho))   # index of THIS segment
                    continue                                          # added after the loop
                h_valve += head_from_bar(dp, rho)
            else:
                h_valve += h.k_valve(vl["type"], vl["opening_pct"]) * v**2 / (2 * h.G)

        # extra losses: per piece, either dp [bar] or K
        h_extra = 0.0
        for x in s["ExtraLoss"]:
            if x["dp_bar"] is not None:
                h_extra += x["quantity"] * head_from_bar(x["dp_bar"], rho)
            else:
                h_extra += x["quantity"] * x["extra_k"] * v**2 / (2 * h.G)

        # reducer in front of this segment (same rule as line_details)
        h_red = 0.0
        if d_prev is not None and d != d_prev:
            angle = s["ReducerAngleDeg"]
            if angle is None:
                h_red = h.reducer_loss(q, d_prev, d, h.DEFAULT_REDUCER_ANGLE) * h.DEFAULT_REDUCER_MARGIN
            else:
                h_red = h.reducer_loss(q, d_prev, d, float(angle))

        results.append({
            "SegmentId": s["SegmentId"], "OperatingCaseId": s["OperatingCaseId"], "LineId": s["LineId"],
            "VelocityMs": v, "Reynolds": re, "FrictionFactor": f,
            "HPipeM": h_pipe, "HFitM": h_fit, "HValveM": h_valve,
            "HReducerM": h_red, "HExtraM": h_extra, "HStaticM": float(s["DzM"]),
        })
        d_prev = d
    # rule of thumb: dp_cv = max(0.5 x other dynamic losses of the line, 0.7 bar)
    # h_fric_line includes other control valves (e.g. FV-2004) but not the pending ones
    if pending:
        h_fric_line = sum(r["HPipeM"] + r["HFitM"] + r["HValveM"] + r["HReducerM"] + r["HExtraM"]
                          for r in results)
        for idx, tag, rho in pending:
            dp = h.control_valve_dp(h_fric_line, rho)
            print(f"   {tag}: Faustregel -> {dp:.3f} bar")     # which valve, which value
            results[idx]["HValveM"] += head_from_bar(dp, rho)
    return results


if __name__ == "__main__":
    with pyodbc.connect(CONN_STR) as conn:
        for case in ("Normal", "Max"):
            for r in calc_segments(load_segments(conn, "100-CW-002", case)):
                print(case, r["SegmentId"],
                      f'v={r["VelocityMs"]:.3f} Re={r["Reynolds"]:.1f} f={r["FrictionFactor"]:.6f}',
                      f'pipe={r["HPipeM"]:.3f} fit={r["HFitM"]:.3f} valve={r["HValveM"]:.3f}',
                      f'red={r["HReducerM"]:.3f} extra={r["HExtraM"]:.3f} stat={r["HStaticM"]:.1f}')