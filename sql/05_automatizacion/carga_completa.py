"""Trabajo programado: extrae del ERP (incremental por defecto) y ejecuta Bronce → Plata → Oro.
Uso: python sql/05_automatizacion/carga_completa.py [inicial|incremental]"""
import re
import subprocess
import sys
import pathlib
import pyodbc
from sqlalchemy import create_engine, text

RAIZ = pathlib.Path(__file__).resolve().parents[2]
MODO = sys.argv[1] if len(sys.argv) > 1 else "incremental"
DRIVER = [d for d in ["ODBC Driver 18 for SQL Server", "ODBC Driver 17 for SQL Server", "SQL Server"] if d in pyodbc.drivers()][0]
dw = create_engine(f"mssql+pyodbc://@localhost/INF432_MESA_221063706?driver={DRIVER.replace(' ', '+')}"
                   "&trusted_connection=yes&TrustServerCertificate=yes")

# Paso 1: extracción del ERP (si falla, no se sigue)
r = subprocess.run([sys.executable, str(RAIZ / "sql" / "01_extraccion_erp" / "extraer_erp.py"), MODO],
                   capture_output=True, text=True)
print(r.stdout)
if r.returncode != 0:
    print("ERROR en la extracción:\n", r.stderr)
    sys.exit(1)
id_carga = int(re.search(r"ID_CARGA=(\d+)", r.stdout).group(1))

# Paso 2: Bronce → Plata → Oro (el procedimiento registra el resultado en control.carga)
try:
    with dw.connect().execution_options(isolation_level="AUTOCOMMIT") as c:
        c.execute(text("EXEC control.usp_carga_completa @id_carga = :i"), {"i": id_carga})
    print(f"Carga {id_carga}: Bronce -> Plata -> Oro completada")
except Exception as e:
    print(f"Carga {id_carga}: ERROR -> {e}")
    sys.exit(1)