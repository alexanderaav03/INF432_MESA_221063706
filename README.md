# INF432_MESA_221063706 · Sistema de soporte a la decisión

**Examen de Mesa · INF432 Sistemas para el Soporte a la Toma de Decisiones · FICCT-UAGRM · Gestión II/2026**
Estudiante: **Alexander Acarapi Villarroel** · Registro: **221063706** · Código de examen: **MESA-221063706**
Docente: Ing. Oscar Abuawad

**Rubro:** Distribuidora de Calzado Bala (Santa Cruz, Bolivia), venta al por mayor en bolivianos (BOB).

## 🎥 Video demostrativo
**Enlace:** `PEGAR AQUÍ EL ENLACE (YouTube no listado o Google Drive)`

## Ficha personal (R = 221063706)
| Elemento | Cálculo | Valor |
|---|---|---|
| Código de examen | MESA- + R | **MESA-221063706** |
| Base de datos (SQL Server) | INF432_MESA_ + R | **INF432_MESA_221063706** |
| Repositorio (GitHub) | INF432_MESA_ + R | **INF432_MESA_221063706** |
| Cliente testigo | «Testigo » + R | **Testigo 221063706** |
| Producto testigo | «Producto testigo » + 4 últimos dígitos | **Producto testigo 3706** |
| Fecha de la fila testigo | Día = 1 + (27 mód 28) = 28 · Mes = 1 + (06 mód 12) = 7 · Año = último año completo de los datos | **28/07/2025** (datos de 2023-01 a 2026-11) |
| Cantidad | 10 + 06 | **16** |
| Precio unitario | 100 + 706 | **806 Bs** |
| Importe | 16 × 806 | **12.896 Bs** |
| Fila sucia 1 (duplicado) | La misma venta testigo registrada otra vez | Línea repetida en la factura testigo |
| Fila sucia 2 (inválida) | Venta del cliente testigo con cantidad −(6 + 1) | Factura **FA-SUCIA-2**, cantidad **−7** |
| Períodos de prueba | 8 + (6 mód 5) | **9 meses** |
| Consigna personal | Último dígito = 6 | Jerarquía de categorías con navegación de profundización en Power BI |

## Matriz de decisiones
| N.º | Decisión | Decisor | Frecuencia | KPI | Técnica |
|---|---|---|---|---|---|
| D1 | ¿Cuánto comprar cada mes? | Jefe de compras | Mensual | MAPE = promedio(\|real − pronóstico\| / real) × 100 | Prophet y ARIMA (serie mensual de ventas) |
| D2 | ¿Qué estrategia comercial aplicar a cada tipo de cliente? | Gerente comercial | Trimestral | Ticket promedio = ventas / facturas | k-means (segmentación de clientes) |
| D3 | ¿A qué clientes llamar para evitar que dejen de comprar? | Ejecutivo de ventas | Mensual | Tasa de abandono = clientes que no volvieron / clientes activos | Árbol de decisión |

## Arquitectura
```
ERP Dolibarr 24 (MariaDB 11.4, Docker) ──┐
                                         ├─ Python (pymysql + pandas) ─► stage ─► bronze ─► silver ─► gold ─► Power BI
Feriados de Bolivia (CSV) ───────────────┘                                    control (carga, marca_agua, bitácora, rechazo)
                                                                              gold ◄─► notebooks de minería (Python)
```
- **ERP:** Dolibarr 24.0.4 sobre MariaDB 11.4 (ver `erp/instalacion.md`).
- **Procesos de negocio:** ventas (`llx_facture`, `llx_facturedet`) y compras (`llx_facture_fourn`, `llx_facture_fourn_det`).
- **Fuente externa:** `data/externa/feriados_bolivia.csv` (feriados nacionales y de Santa Cruz, 2023 a 2026).
- **Data warehouse:** SQL Server 2025, base `INF432_MESA_221063706`, esquemas `stage`, `bronze`, `silver`, `gold`, `control`.
- **Oro:** constelación `fact_venta` + `fact_compra` con dimensiones conformadas `dim_fecha`, `dim_producto` (SCD 2), `dim_ciudad`, y `dim_cliente`, `dim_proveedor` (SCD 1).
- **Carga incremental:** marca de agua por la columna `tms` de cada tabla del ERP, guardada en `control.marca_agua`.
- **Automatización:** tarea del Programador de tareas de Windows `INF432_MESA_221063706_CargaDW` (diaria, 23:00).

## Estructura del repositorio
```
erp/                    instalación del ERP (docker-compose) y scripts de datos y filas sucias
data/externa/           fuente externa (feriados)
sql/00_base_y_esquemas  base, esquemas y tablas de control
sql/01_extraccion_erp   extracción inicial e incremental desde MariaDB
sql/02_bronze           tablas y procedimiento de Bronce
sql/03_silver           tablas, reglas de calidad y procedimiento de Plata
sql/04_gold             constelación, SCD 2, procedimiento de Oro y vistas para minería
sql/05_automatizacion   orquestador, script de carga y tarea programada
sql/06_consultas        6 consultas analíticas (ROLLUP, CUBE, LAG, RANK, NTILE)
sql/ejecutar_todo.sql   carga completa desde cero
mineria/                01 Prophet · 02 ARIMA y comparación · 03 k-means · 04 árbol de decisión
consigna_personal/      solución de la consigna del dígito 6
powerbi/                INF432_MESA_221063706_Informes.pbix y .pdf (7 páginas)
docs/                   informe técnico (.docx y .pdf) y bitácora ETL (.pdf)
```

## Cómo reconstruir todo
1. **Requisitos:** Docker Desktop, SQL Server 2022 o superior con autenticación de Windows, ODBC Driver 17 o 18, Python 3.12 o superior, Power BI Desktop.
2. **ERP:**
   ```powershell
   cd erp
   docker compose up -d          # MariaDB en el puerto 3307 y Dolibarr en http://localhost:8080
   ```
   Completar el asistente de Dolibarr (ver `erp/instalacion.md`) y generar los datos:
   ```powershell
   python erp\datos\01_generar_datos.py
   ```
   Crear la fila testigo desde la interfaz (Facturación → Nueva factura) y luego las filas sucias:
   ```powershell
   Get-Content erp\datos\02_filas_sucias.sql | docker exec -i erp_mariadb mariadb -uroot -proot123 dolibarr
   ```
   (`erp/datos/00_reiniciar_testigo.sql` borra la factura testigo y las sucias para repetir la demostración.)
3. **Entorno de Python:**
   ```powershell
   python -m venv .venv
   .venv\Scripts\Activate.ps1
   pip install -r mineria\requirements.txt
   ```
4. **Data warehouse:** abrir `sql/ejecutar_todo.sql` en SSMS, activar **Consulta → Modo SQLCMD** y pulsar F5.
   Crea la base, las capas y ejecuta la carga inicial. Para una carga incremental:
   ```powershell
   python sql\05_automatizacion\carga_completa.py incremental
   ```
5. **Tarea programada:**
   ```powershell
   schtasks /create /tn "INF432_MESA_221063706_CargaDW" /tr "C:\INF432_MESA_221063706\sql\05_automatizacion\carga_programada.bat" /sc daily /st 23:00
   ```
6. **Minería:** ejecutar `mineria/01` a `04` en orden (Run All). Los resultados se guardan en `gold.resultado_*`.
7. **Power BI:** abrir `powerbi/INF432_MESA_221063706_Informes.pbix` → Inicio → Actualizar.

## Resultados principales
| Decisión | Resultado |
|---|---|
| D1 | MAPE promedio (3 cortes × 9 meses): **Prophet 15,18 %**, ARIMA 16,37 %, referencia ingenua 19,57 % → se elige Prophet. Pronóstico de los próximos 12 meses ≈ 8,98 millones de Bs. |
| D2 | k = 3 (silueta 0,286): Frecuentes (139 clientes, 80,5 % de las ventas), Ocasionales (64), Dormidos (38). |
| D3 | Tasa de abandono 22,4 %. Árbol: AUC 0,757, recall 0,75. 81 clientes a llamar. |

## Seguridad
No se suben contraseñas de producción. Las credenciales del ERP del `docker-compose.yml` son solo de un laboratorio local.
El DW usa autenticación de Windows. Los datos de clientes son ficticios (generados).

## Uso de IA
Se usó Claude (Anthropic) como apoyo puntual en las partes de mayor dificultad: la explicación y el código base de los modelos de minería, la configuración de Docker y Dolibarr, el código de referencia de los procedimientos SQL y la solución de errores puntuales en Power BI. Las decisiones de negocio, la ejecución y verificación de cada script, la construcción de las páginas de Power BI y la corrección de los errores fueron hechas por el estudiante. Detalle en el anexo A del informe.
