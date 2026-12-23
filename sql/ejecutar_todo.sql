-- =====================================================================
-- ejecutar_todo.sql · MESA-221063706
-- Carga completa desde cero: ERP -> Bronce -> Plata -> Oro.
-- Ejecutar en SSMS con el MODO SQLCMD activado
-- (menú Consulta -> Modo SQLCMD) y luego F5.
-- Requisitos: contenedores del ERP encendidos (docker start erp_mariadb erp_dolibarr)
-- y el entorno .venv creado en la carpeta del repositorio.
-- =====================================================================
:setvar RAIZ "C:\INF432_MESA_221063706"
:on error exit

PRINT '1) Base de datos, esquemas y tablas de control';
:r $(RAIZ)\sql\00_base_y_esquemas\01_crear_base.sql

PRINT '2) Capa Bronce: tablas y procedimiento';
:r $(RAIZ)\sql\02_bronze\01_bronce.sql

PRINT '3) Capa Plata: tablas, reglas de calidad y procedimiento';
:r $(RAIZ)\sql\03_silver\01_plata.sql

PRINT '4) Capa Oro: constelación, SCD tipo 2 y procedimiento';
:r $(RAIZ)\sql\04_gold\01_oro.sql

PRINT '5) Vistas y tablas de resultados para la minería';
:r $(RAIZ)\sql\04_gold\02_vistas_mineria.sql

PRINT '6) Orquestador de la carga completa';
:r $(RAIZ)\sql\05_automatizacion\01_carga_completa.sql

PRINT '7) Extracción inicial desde el ERP y carga Bronce -> Plata -> Oro';
!! cd /d $(RAIZ) && .venv\Scripts\python.exe sql\05_automatizacion\carga_completa.py inicial
GO

-- 8) Comprobación final
USE INF432_MESA_221063706;
SELECT * FROM control.carga;
SELECT etapa, tabla, filas_leidas, filas_insertadas, filas_rechazadas, mensaje FROM control.bitacora ORDER BY id;
SELECT * FROM control.rechazo;
GO
-- Después: ejecutar los notebooks de mineria/ (01 a 04) y actualizar Power BI.
