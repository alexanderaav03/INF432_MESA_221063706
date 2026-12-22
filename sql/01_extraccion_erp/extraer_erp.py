"""Extracción directa de la base del ERP (Dolibarr en MariaDB) + fuente externa → stage en SQL Server.
Uso:  python sql/01_extraccion_erp/extraer_erp.py inicial
      python sql/01_extraccion_erp/extraer_erp.py incremental"""
import sys
import pathlib
import warnings
from datetime import datetime
import pandas as pd
import pymysql
import pyodbc
from sqlalchemy import create_engine, text

warnings.filterwarnings("ignore")
MODO = sys.argv[1] if len(sys.argv) > 1 else "incremental"
RAIZ = pathlib.Path(__file__).resolve().parents[2]          # carpeta del proyecto (ruta relativa)

# Conexión al data warehouse (SQL Server, autenticación de Windows)
DRIVER = [d for d in ["ODBC Driver 18 for SQL Server", "ODBC Driver 17 for SQL Server", "SQL Server"] if d in pyodbc.drivers()][0]
dw = create_engine(f"mssql+pyodbc://@localhost/INF432_MESA_221063706?driver={DRIVER.replace(' ', '+')}"
                   "&trusted_connection=yes&TrustServerCertificate=yes", fast_executemany=True)

# Conexión directa a la base del ERP (MariaDB en Docker, puerto 3307)
erp = pymysql.connect(host="127.0.0.1", port=3307, user="dolibarr", password="dolibarr123", database="dolibarr")

# Consultas al ERP. True = incremental por marca de agua (tms = fecha de modificación)
CONSULTAS = {
    "llx_societe":   ("SELECT rowid, nom, client, fournisseur, code_client, code_fournisseur, town, status, datec, tms FROM llx_societe WHERE tms > %s", True),
    "llx_product":   ("SELECT rowid, ref, label, price, cost_price, fk_product_type, tosell, datec, tms FROM llx_product WHERE tms > %s", True),
    "llx_facture":   ("SELECT rowid, ref, fk_soc, datef, fk_statut, total_ht, datec, tms FROM llx_facture WHERE tms > %s", True),
    "llx_facturedet": ("SELECT d.rowid, d.fk_facture, d.fk_product, d.qty, d.subprice, d.total_ht, d.buy_price_ht, d.description, f.tms "
                       "FROM llx_facturedet d JOIN llx_facture f ON f.rowid = d.fk_facture WHERE f.tms > %s", True),
    "llx_facture_fourn": ("SELECT rowid, ref, fk_soc, datef, fk_statut, total_ht, datec, tms FROM llx_facture_fourn WHERE tms > %s", True),
    "llx_facture_fourn_det": ("SELECT d.rowid, d.fk_facture_fourn, d.fk_product, d.qty, d.pu_ht, d.total_ht, f.tms "
                              "FROM llx_facture_fourn_det d JOIN llx_facture_fourn f ON f.rowid = d.fk_facture_fourn WHERE f.tms > %s", True),
    "llx_categorie":         ("SELECT rowid, fk_parent, label, type FROM llx_categorie", False),          # catálogo pequeño: completo
    "llx_categorie_product": ("SELECT fk_categorie, fk_product FROM llx_categorie_product", False),
}

with dw.begin() as c:   # 1) abrir la carga en la tabla de control
    id_carga = c.execute(text("INSERT INTO control.carga (tipo) OUTPUT inserted.id_carga VALUES (:t)"),
                         {"t": MODO.upper()}).scalar()
print(f"Carga {id_carga} ({MODO.upper()})")

for tabla, (sql, incremental) in CONSULTAS.items():          # 2) extraer cada tabla del ERP
    marca = datetime(1900, 1, 1)
    if MODO == "incremental" and incremental:
        with dw.connect() as c:
            fila = c.execute(text("SELECT ultima_marca FROM control.marca_agua WHERE tabla_origen = :t"), {"t": tabla}).first()
            if fila:
                marca = fila[0]
    df = pd.read_sql(sql, erp, params=(marca,) if incremental else None)
    df.to_sql(tabla, dw, schema="stage", if_exists="replace", index=False)     # aterriza en stage
    with dw.begin() as c:
        c.execute(text("INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas, mensaje) "
                       "VALUES (:i, 'EXTRACCION', :t, :n, :n, :m)"),
                  {"i": id_carga, "t": tabla, "n": len(df), "m": f"marca usada: {marca}"})
        if incremental and len(df):                                             # 3) guardar la nueva marca de agua
            c.execute(text("MERGE control.marca_agua AS d USING (SELECT :t AS t, :m AS m) AS o ON d.tabla_origen = o.t "
                           "WHEN MATCHED THEN UPDATE SET ultima_marca = o.m, actualizado = SYSDATETIME() "
                           "WHEN NOT MATCHED THEN INSERT (tabla_origen, ultima_marca) VALUES (o.t, o.m);"),
                      {"t": tabla, "m": df["tms"].max().to_pydatetime()})
    print(f"  {tabla:24s} {len(df):6d} filas (marca {marca})")

feriados = pd.read_csv(RAIZ / "data" / "externa" / "feriados_bolivia.csv")      # 4) fuente externa
feriados.to_sql("feriados", dw, schema="stage", if_exists="replace", index=False)
with dw.begin() as c:
    c.execute(text("INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) "
                   "VALUES (:i, 'EXTRACCION', 'feriados', :n, :n)"), {"i": id_carga, "n": len(feriados)})
print(f"  {'feriados (CSV externo)':24s} {len(feriados):6d} filas")
print(f"ID_CARGA={id_carga}")