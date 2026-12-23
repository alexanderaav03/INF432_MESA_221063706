# Instalación del ERP · MESA-221063706

- **ERP:** Dolibarr ERP & CRM 24.0.4 (imagen oficial `dolibarr/dolibarr:latest`)
- **Motor de base de datos:** MariaDB 11.4 (motor original de Dolibarr)
- **Cómo se instaló:** con Docker Desktop, usando `erp/docker-compose.yml`

## Pasos
1. `cd erp`
2. `docker compose up -d` → enciende dos contenedores:
   - `erp_mariadb`: base de datos del ERP (puerto 3307 en Windows)
   - `erp_dolibarr`: interfaz web del ERP (http://localhost:8080)
3. La primera vez, Dolibarr crea sus tablas automáticamente (2 a 4 minutos).
   Se espera a que el registro muestre "resuming normal operations".
4. Ingreso: usuario `admin` (contraseña de laboratorio, solo local).

## Configuración de la empresa
1. **Inicio → Configuración → Empresa/Organización:** nombre "Distribuidora de Calzado Bala",
   país **Bolivia**, ciudad Santa Cruz de la Sierra, moneda **Bolivianos (BOB)**.
2. **Impuestos:** se desactiva el impuesto a las ventas y se agrega una tasa de IVA de 0 % para Bolivia:
   ```sql
   INSERT INTO llx_c_tva (fk_pays, taux, recuperableonly, note, active)
   SELECT rowid, 0, 0, 'Sin IVA', 1 
   FROM llx_c_country 
   WHERE code = 'BO';
   ```
3. **Módulos activados:** Terceros, Productos, Categorías, Facturas de clientes, Facturas de proveedores y Stock.

## Datos
- `erp/datos/01_generar_datos.py`: genera los datos en la base del ERP (semilla 221063706).
- La **fila testigo** se crea desde la interfaz: Facturación → Nueva factura.
- `erp/datos/02_filas_sucias.sql`: inserta las dos filas sucias.
- `erp/datos/00_reiniciar_testigo.sql`: borra la factura testigo y las sucias para repetir la demostración.

## Base de datos del ERP
- Nombre: `dolibarr`
- Tablas principales usadas: `llx_societe` (clientes y proveedores), `llx_product` (productos),
  `llx_categorie` y `llx_categorie_product` (categorías), `llx_facture` y `llx_facturedet` (ventas),
  `llx_facture_fourn` y `llx_facture_fourn_det` (compras).