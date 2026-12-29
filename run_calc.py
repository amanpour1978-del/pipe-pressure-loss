import pyodbc
from db_input import CONN_STR, load_segments
from calc_from_db import calc_segments

COLS = ["SegmentId", "OperatingCaseId", "LineId", "VelocityMs", "Reynolds", "FrictionFactor",
        "HPipeM", "HFitM", "HValveM", "HReducerM", "HExtraM", "HStaticM"]

SQL_DELETE = "DELETE FROM dbo.CalcResult WHERE LineId = ? AND OperatingCaseId = ?;"
SQL_INSERT = (f"INSERT INTO dbo.CalcResult ({', '.join(COLS)}) "
              f"VALUES ({', '.join('?' * len(COLS))});")

SQL_CASES = """
SELECT l.LineNumber, oc.CaseName
FROM dbo.OperatingCase AS oc
JOIN dbo.Line AS l ON l.LineId = oc.LineId
ORDER BY l.LineNumber, oc.CaseName;
"""


def save_results(conn, results):
    """Replace all results of one line + operating case in ONE transaction."""
    if not results:
        return 0
    line_id, case_id = results[0]["LineId"], results[0]["OperatingCaseId"]
    cur = conn.cursor()
    cur.fast_executemany = True                      # send all rows in one round trip
    try:
        cur.execute(SQL_DELETE, line_id, case_id)
        cur.executemany(SQL_INSERT, [tuple(r[c] for c in COLS) for r in results])
        conn.commit()
    except Exception:
        conn.rollback()                              # old results stay untouched
        raise
    return len(results)


def run(conn, line_number, case_name):
    results = calc_segments(load_segments(conn, line_number, case_name))   # calculate first ...
    n = save_results(conn, results)                                       # ... then write
    print(f"{line_number} / {case_name}: {n} Segmente gespeichert")


if __name__ == "__main__":
    with pyodbc.connect(CONN_STR) as conn:
        cases = conn.cursor().execute(SQL_CASES).fetchall()
        ok, skipped = 0, []
        for line_number, case_name in cases:
            try:
                run(conn, line_number, case_name)
                ok += 1
            except Exception as e:                       # one bad line must not stop the others
                skipped.append(f"{line_number} / {case_name}: {type(e).__name__}: {e}")
        print(f"\n{ok} von {len(cases)} Betriebsfaellen berechnet")
        for s in skipped:
            print("  uebersprungen ->", s)