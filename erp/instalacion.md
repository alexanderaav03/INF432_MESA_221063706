# Instalación del ERP

- **ERP:** Dolibarr (imagen oficial `dolibarr/dolibarr:latest`)
- **Motor de base de datos:** MariaDB 11.4 (motor original de Dolibarr)
- **Cómo se instaló:** con Docker Desktop, usando `erp/docker-compose.yml`

## Pasos
1. `cd erp`
2. `docker compose up -d` → enciende dos contenedores:
   - `erp_mariadb`: base de datos del ERP (puerto 3307 en Windows)
   - `erp_dolibarr`: interfaz web del ERP (http://localhost:8080)
3. La primera vez Dolibarr crea sus tablas automáticamente (2 a 4 minutos).
4. Ingreso: usuario `admin` (contraseña de laboratorio, solo local).

## Base de datos del ERP
- Nombre: `dolibarr`
- Tablas principales usadas: `llx_societe` (clientes y proveedores), `llx_product` (productos),
  `llx_categorie` (categorías), `llx_facture` y `llx_facturedet` (ventas),
  `llx_facture_fourn` y `llx_facture_fourn_det` (compras).