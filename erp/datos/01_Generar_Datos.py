"""Genera 3 años de datos (2023-01 a 2026-11) DENTRO de la base del ERP Dolibarr (MariaDB).
Ejecutar una sola vez: python erp/datos/01_generar_datos.py"""
import random
from datetime import date, datetime, timedelta
import pymysql

random.seed(221063706)                       # semilla fija: siempre genera los mismos datos
conn = pymysql.connect(host="127.0.0.1", port=3307, user="dolibarr",
                       password="dolibarr123", database="dolibarr", autocommit=False)
cur = conn.cursor()

# --- columnas que existen en cada tabla (para no fallar si cambia la versión de Dolibarr)
def columnas(tabla):
    cur.execute("SELECT COLUMN_NAME FROM information_schema.COLUMNS "
                "WHERE TABLE_SCHEMA='dolibarr' AND TABLE_NAME=%s", (tabla,))
    return {r[0] for r in cur.fetchall()}
COLS = {}
def insertar(tabla, fila):
    """Inserta un diccionario en la tabla usando solo las columnas que existen; devuelve el id."""
    if tabla not in COLS:
        COLS[tabla] = columnas(tabla)
    datos = {k: v for k, v in fila.items() if k in COLS[tabla]}
    sql = f"INSERT INTO {tabla} ({','.join(datos)}) VALUES ({','.join(['%s']*len(datos))})"
    cur.execute(sql, list(datos.values()))
    return cur.lastrowid

# --- evita generar dos veces
cur.execute("SELECT COUNT(*) FROM llx_product WHERE ref LIKE 'CAL-%'")
if cur.fetchone()[0] > 0:
    raise SystemExit("Los datos ya fueron generados. No se ejecuta de nuevo.")

 
ahora = datetime.now()
cur.execute("SELECT rowid FROM llx_c_country WHERE code='BO'")
pais_bo = cur.fetchone()[0]

# 1) CATEGORÍAS: jerarquía Calzado > Familia > Subfamilia (consigna personal, dígito 6)
jerarquia = {
    "Sandalias": ["Chinelas", "Sandalias de cuero"],
    "Zapatillas": ["Deportivas", "Urbanas"],
    "Botas": ["Botas de lluvia", "Botines"],
    "Zapatos": ["Formales", "Escolares"],
}
raiz = insertar("llx_categorie", {"entity": 1, "fk_parent": 0, "label": "Calzado", "type": 0, "visible": 1})
subcats = []                                   # (id_subfamilia, familia, subfamilia)
for fam, subs in jerarquia.items():
    id_fam = insertar("llx_categorie", {"entity": 1, "fk_parent": raiz, "label": fam, "type": 0, "visible": 1})
    for sub in subs:
        id_sub = insertar("llx_categorie", {"entity": 1, "fk_parent": id_fam, "label": sub, "type": 0, "visible": 1})
        subcats.append((id_sub, fam, sub))

# 2) PRODUCTOS: 6 por subfamilia = 48, con precio y costo en bolivianos
rango_precio = {"Sandalias": (35, 120), "Zapatillas": (150, 420), "Botas": (120, 380), "Zapatos": (110, 350)}
productos = []                                 # (id, precio, costo, familia)
n = 1
for id_sub, fam, sub in subcats:
    for m in range(1, 7):
        precio = round(random.uniform(*rango_precio[fam]), 0)
        costo = round(precio * random.uniform(0.55, 0.70), 2)
        pid = insertar("llx_product", {
            "ref": f"CAL-{n:03d}", "entity": 1, "label": f"{sub} modelo {m:02d}",
            "price": precio, "price_ttc": precio, "price_base_type": "HT", "tva_tx": 0,
            "cost_price": costo, "tosell": 1, "tobuy": 1, "fk_product_type": 0,
            "datec": ahora, "fk_user_author": 1})
        insertar("llx_categorie_product", {"fk_categorie": id_sub, "fk_product": pid})
        productos.append((pid, precio, costo, fam))
        n += 1

# 3) ALMACENES y stock actual
almacenes = []
for ref, ciudad in [("ALM-CENTRAL", "Santa Cruz de la Sierra"), ("ALM-NORTE", "Montero")]:
    almacenes.append(insertar("llx_entrepot", {"ref": ref, "entity": 1, "statut": 1,
                                               "description": f"Almacén {ciudad}", "town": ciudad,
                                               "lieu": ciudad, "datec": ahora}))
for pid, *_ in productos:
    for aid in almacenes:
        insertar("llx_product_stock", {"fk_product": pid, "fk_entrepot": aid,
                                       "reel": random.randint(20, 400)})

# 4) TERCEROS: 240 clientes y 8 proveedores (sin datos personales)
ciudades = ["Santa Cruz de la Sierra"] * 6 + ["Montero", "Warnes", "Cotoca", "La Guardia",
                                              "Cochabamba", "Trinidad"]
clientes, pesos = [], []
for i in range(1, 241):
    cid = insertar("llx_societe", {"nom": f"Cliente {i:04d}", "entity": 1, "client": 1,
                                   "fournisseur": 0, "code_client": f"CU{i:04d}", "status": 1,
                                   "fk_pays": pais_bo, "town": random.choice(ciudades),
                                   "datec": datetime(2022, 12, 1), "fk_user_creat": 1})
    clientes.append(cid)
    pesos.append(random.paretovariate(1.6))    # pocos clientes compran mucho (mayoristas)
proveedores = [insertar("llx_societe", {"nom": f"Proveedor {i:02d}", "entity": 1, "client": 0,
                                        "fournisseur": 1, "code_fournisseur": f"SU{i:02d}",
                                        "status": 1, "fk_pays": pais_bo, "town": "Santa Cruz de la Sierra",
                                        "datec": datetime(2022, 12, 1), "fk_user_creat": 1})
               for i in range(1, 9)]

# 5) VENTAS: facturas de cliente 2023-01-01 a 2026-11-30
estacional = {1: .80, 2: .82, 3: .95, 4: .95, 5: 1.0, 6: 1.05, 7: 1.10,
              8: 1.0, 9: 1.0, 10: 1.05, 11: 1.15, 12: 1.55}
peso_familia = {"Sandalias": 4, "Zapatillas": 2, "Botas": 1, "Zapatos": 2}
prod_pesos = [peso_familia[p[3]] for p in productos]
dia, fin = date(2023, 1, 1), date(2026, 11, 30)
nfac, nlin = 0, 0
while dia <= fin:
    if dia.weekday() != 6 or random.random() < 0.3:          # domingo casi cerrado
        anios = (dia - date(2023, 1, 1)).days / 365
        media = 3.0 * (1 + 0.12 * anios) * estacional[dia.month]   # crece 12 % por año
        for _ in range(max(0, int(random.gauss(media, 1.2)))):
            nfac += 1
            hora = datetime(dia.year, dia.month, dia.day, random.randint(8, 19), random.randint(0, 59))
            ref = f"FA{dia:%y%m}-{nfac:05d}"
            fid = insertar("llx_facture", {"ref": ref, "entity": 1, "type": 0,
                                           "fk_soc": random.choices(clientes, pesos)[0],
                                           "datec": hora, "datef": dia, "date_valid": hora,
                                           "date_lim_reglement": dia + timedelta(days=30),
                                           "fk_statut": 2, "paye": 1, "total_ht": 0, "total_tva": 0,
                                           "total_ttc": 0, "fk_user_author": 1, "fk_user_valid": 1,
                                           "multicurrency_code": "BOB"})
            total = 0
            for rang, (pid, precio, costo, fam) in enumerate(
                    random.sample(random.choices(productos, prod_pesos, k=8), random.randint(1, 5)), 1):
                if pid in [x for x in []]:
                    continue
                qty = random.choice([6, 12, 12, 24, 36]) if random.random() < .6 else random.randint(1, 10)
                pu = round(precio * random.uniform(0.92, 1.0), 2)     # descuento mayorista
                linea = round(qty * pu, 2)
                insertar("llx_facturedet", {"fk_facture": fid, "fk_product": pid,
                                            "description": "", "qty": qty, "subprice": pu,
                                            "tva_tx": 0, "total_ht": linea, "total_tva": 0,
                                            "total_ttc": linea, "product_type": 0, "rang": rang,
                                            "buy_price_ht": costo})
                total += linea
                nlin += 1
            cur.execute("UPDATE llx_facture SET total_ht=%s, total_ttc=%s WHERE rowid=%s",
                        (total, total, fid))
    dia += timedelta(days=1)

# 6) COMPRAS: una factura de proveedor por mes y por proveedor
nfp = 0
for anio in range(2023, 2027):
    for mes in range(1, 13):
        if date(anio, mes, 1) > fin:
            break
        for prov in proveedores:
            nfp += 1
            dfac = date(anio, mes, random.randint(1, 10))
            ffid = insertar("llx_facture_fourn", {"ref": f"SI{anio % 100:02d}{mes:02d}-{nfp:04d}",
                                                  "ref_supplier": f"PROV-{nfp:05d}", "entity": 1,
                                                  "type": 0, "fk_soc": prov, "datec": dfac, "datef": dfac,
                                                  "fk_statut": 2, "paye": 1, "total_ht": 0,
                                                  "total_tva": 0, "total_ttc": 0,
                                                  "fk_user_author": 1, "multicurrency_code": "BOB"})
            total = 0
            for rang, (pid, precio, costo, fam) in enumerate(random.sample(productos, 4), 1):
                qty = random.choice([24, 36, 48, 60, 72])
                linea = round(qty * costo, 2)
                insertar("llx_facture_fourn_det", {"fk_facture_fourn": ffid, "fk_product": pid,
                                                   "description": "", "pu_ht": costo, "qty": qty,
                                                   "tva_tx": 0, "total_ht": linea, "tva": 0,
                                                   "total_tva": 0, "total_ttc": linea,
                                                   "product_type": 0, "rang": rang})
                total += linea
            cur.execute("UPDATE llx_facture_fourn SET total_ht=%s, total_ttc=%s WHERE rowid=%s",
                        (total, total, ffid))

conn.commit()
print(f"Listo: {len(productos)} productos, {len(clientes)} clientes, {len(proveedores)} proveedores")
print(f"Ventas: {nfac} facturas y {nlin} líneas | Compras: {nfp} facturas")