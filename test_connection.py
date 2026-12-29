import pyodbc

CONN_STR = (
    "DRIVER={ODBC Driver 18 for SQL Server};"
    "SERVER=localhost;"                 # name of your SQL Server instance
    "DATABASE=PipingHydraulics;"
    "Trusted_Connection=yes;"           # Windows login, no password in code
    "TrustServerCertificate=yes;"       # local server, self-signed certificate
)

with pyodbc.connect(CONN_STR) as conn:
    cur = conn.cursor()
    cur.execute("SELECT COUNT(*) FROM dbo.vwSegmentInput;")
    print("Zeilen in vwSegmentInput:", cur.fetchone()[0])    # 18