"""Funciones compartidas por los notebooks:
 leer de la capa Oro, guardar en Oro y evaluar pronósticos."""
import numpy as np
import pandas as pd
import pyodbc
from sqlalchemy import create_engine, text

SEMILLA = 3706            # semilla fija (últimos 4 dígitos del registro)
PRUEBA = 9                # períodos de prueba de la ficha: 8 + (6 mód 5)
CORTES = [6, 3, 0]        # 3 cortes temporales: la prueba termina 6, 3 y 0 meses antes del final

DRIVER = [d for d in ["ODBC Driver 18 for SQL Server", "ODBC Driver 17 for SQL Server", "SQL Server"] if d in pyodbc.drivers()][0]
motor = create_engine(f"mssql+pyodbc://@localhost/INF432_MESA_221063706?driver={DRIVER.replace(' ', '+')}"
                      "&trusted_connection=yes&TrustServerCertificate=yes", fast_executemany=True)

def leer_oro(sql):
    """Lee una consulta de la capa Oro y la devuelve como tabla de pandas."""
    return pd.read_sql(text(sql), motor)

def guardar_oro(df, tabla, borrar_donde=None):
    """Guarda resultados en gold.<tabla>; antes borra la ejecución anterior (re-ejecutable)."""
    with motor.begin() as c:
        if borrar_donde:
            c.execute(text(f"DELETE FROM gold.{tabla} WHERE {borrar_donde}"))
    df.to_sql(tabla, motor, schema="gold", if_exists="append", index=False)

def cargar_serie():
    """Serie mensual de ventas (Bs) desde gold.vw_serie_mensual."""
    s = leer_oro("SELECT mes, importe FROM gold.vw_serie_mensual ORDER BY mes")
    s["mes"] = pd.to_datetime(s["mes"])
    s["importe"] = s["importe"].astype(float)
    return s

def particion(serie, desplazamiento):
    """Corte temporal: entrenamiento = todo lo anterior; prueba = los 9 meses siguientes."""
    fin = len(serie) - desplazamiento
    return serie.iloc[:fin - PRUEBA], serie.iloc[fin - PRUEBA:fin]

def mape(real, pron):
    return float(np.mean(np.abs((np.asarray(real) - np.asarray(pron)) / np.asarray(real))) * 100)

def rmse(real, pron):
    return float(np.sqrt(np.mean((np.asarray(real) - np.asarray(pron)) ** 2)))