/* 02_vistas_mineria.sql 
· Vistas de la capa Oro que leen los notebooks de minería */
USE INF432_MESA_221063706;
GO
-- D1 · Serie mensual de ventas (47 meses): la leen Prophet y ARIMA
CREATE OR ALTER VIEW gold.vw_serie_mensual AS
SELECT DATEFROMPARTS(f.anio, f.mes, 1) AS mes,
       SUM(v.importe)  AS importe,
       SUM(v.cantidad) AS unidades
FROM gold.fact_venta v
JOIN gold.dim_fecha f ON f.fecha_key = v.fecha_key
WHERE f.fecha BETWEEN '2023-01-01' AND '2026-11-30'
GROUP BY f.anio, f.mes;
GO

-- D2 · Perfil de cada cliente: lo lee k-means
CREATE OR ALTER VIEW gold.vw_cliente_perfil AS
SELECT c.cliente_key, c.codigo, c.ciudad,
       COUNT(DISTINCT v.referencia)  AS facturas,
       SUM(v.importe)  AS importe_total,
       SUM(v.importe) / COUNT(DISTINCT v.referencia) AS ticket_promedio,
       DATEDIFF(DAY, MAX(f.fecha), '2026-11-30') AS dias_sin_comprar,
       SUM(CASE WHEN p.familia = 'Sandalias' THEN v.importe ELSE 0 END) / SUM(v.importe) AS pct_sandalias
FROM gold.fact_venta v
JOIN gold.dim_cliente c  ON c.cliente_key = v.cliente_key
JOIN gold.dim_fecha f    ON f.fecha_key = v.fecha_key
JOIN gold.dim_producto p ON p.producto_key = v.producto_key
WHERE c.cliente_key > 0
GROUP BY c.cliente_key, c.codigo, c.ciudad;
GO

-- D3 · Abandono: comportamiento hasta el 30/06/2026 y si compró o no después (lo lee el árbol)
CREATE OR ALTER VIEW gold.vw_cliente_abandono AS
WITH antes AS (
    SELECT v.cliente_key,
           COUNT(DISTINCT v.referencia)   AS facturas,
           SUM(v.importe)   AS importe_total,
           SUM(v.importe) / COUNT(DISTINCT v.referencia)   AS ticket_promedio,
           DATEDIFF(DAY, MAX(f.fecha), '2026-06-30')  AS dias_sin_comprar,
           COUNT(DISTINCT p.familia) AS familias_distintas,
           DATEDIFF(DAY, MIN(f.fecha), '2026-06-30')  AS antiguedad_dias
    FROM gold.fact_venta v
    JOIN gold.dim_fecha f    ON f.fecha_key = v.fecha_key
    JOIN gold.dim_producto p ON p.producto_key = v.producto_key
    WHERE f.fecha <= '2026-06-30' AND v.cliente_key > 0
    GROUP BY v.cliente_key
),
despues AS (
    SELECT DISTINCT v.cliente_key
    FROM gold.fact_venta v
    JOIN gold.dim_fecha f ON f.fecha_key = v.fecha_key
    WHERE f.fecha BETWEEN '2026-07-01' AND '2026-11-30'
)
SELECT a.*, CASE WHEN d.cliente_key IS NULL THEN 1 ELSE 0 END AS abandono
FROM antes a
LEFT JOIN despues d ON d.cliente_key = a.cliente_key;
GO

-- Tablas de Oro donde la minería guarda sus resultados
DROP TABLE IF EXISTS gold.resultado_pronostico, gold.resultado_metrica, gold.resultado_segmento, gold.resultado_abandono;
CREATE TABLE gold.resultado_pronostico (modelo VARCHAR(20), 
                                        corte INT, 
                                        mes DATE, 
                                        real DECIMAL(18,2), 
                                        pronostico DECIMAL(18,2), 
                                        limite_inferior DECIMAL(18,2), 
                                        limite_superior DECIMAL(18,2), 
                                        tipo VARCHAR(10), 
                                        fecha_ejecucion DATETIME2 DEFAULT SYSDATETIME()
                                        );
CREATE TABLE gold.resultado_metrica (modelo VARCHAR(30), 
                                     metrica VARCHAR(30), 
                                     valor DECIMAL(18,4), 
                                     detalle NVARCHAR(200), 
                                     fecha_ejecucion DATETIME2 DEFAULT SYSDATETIME()
                                     );
CREATE TABLE gold.resultado_segmento (cliente_key INT, 
                                      segmento INT, 
                                      nombre_segmento NVARCHAR(60), 
                                      fecha_ejecucion DATETIME2 DEFAULT SYSDATETIME()
                                      );
CREATE TABLE gold.resultado_abandono (cliente_key INT, 
                                      abandono_real INT, 
                                      abandono_predicho INT, 
                                      probabilidad DECIMAL(9,4), 
                                      fecha_ejecucion DATETIME2 DEFAULT SYSDATETIME()
                                      );
GO