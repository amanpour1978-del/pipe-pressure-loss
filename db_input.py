import json
import pyodbc

CONN_STR = (
    "DRIVER={ODBC Driver 18 for SQL Server};"
    "SERVER=localhost;"
    "DATABASE=PipingHydraulics;"
    "Trusted_Connection=yes;"
    "TrustServerCertificate=yes;"
)

SQL_INPUT = """
SELECT LineId, OperatingCaseId, SegmentId, Seq,
       FlowM3h, DensityKgM3, ViscosityCst,
       Nps, Schedule, InnerDiameterMm, RoughnessMm,
       LengthM, DzM, ReducerAngleDeg,
       FittingsJson, ValvesJson, ExtraLossJson
FROM dbo.vwSegmentInput
WHERE LineNumber = ? AND CaseName = ?
ORDER BY Seq;
"""


def load_segments(conn, line_number, case_name):
    """One dict per segment, JSON columns turned into Python lists."""
    cur = conn.cursor()
    cur.execute(SQL_INPUT, line_number, case_name)
    cols = [c[0] for c in cur.description]
    segments = []
    for row in cur.fetchall():
        seg = dict(zip(cols, row))
        seg["Fittings"] = json.loads(seg.pop("FittingsJson"))
        seg["Valves"] = json.loads(seg.pop("ValvesJson"))
        seg["ExtraLoss"] = json.loads(seg.pop("ExtraLossJson"))
        segments.append(seg)
    return segments


if __name__ == "__main__":
    with pyodbc.connect(CONN_STR) as conn:
        for seg in load_segments(conn, "100-CW-002", "Normal"):
            print(seg["Seq"], seg["Nps"], seg["InnerDiameterMm"], seg["LengthM"])
            print("   Fittings :", seg["Fittings"])
            print("   Valves   :", [(v["tag"], v["type"]) for v in seg["Valves"]])
            print("   ExtraLoss:", seg["ExtraLoss"])