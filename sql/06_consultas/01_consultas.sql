/* 01_consultas.sql · 
   6 consultas analíticas sobre la capa Oro (MESA-221063706) */
USE INF432_MESA_221063706;
GO

-- Consulta 1 (D1) Ventas por año y mes con SUBTOTALES por año y TOTAL general (ROLLUP)
SELECT f.anio, f.mes, SUM(v.importe) AS importe, SUM(v.cantidad) AS unidades
FROM gold.fact_venta v
JOIN gold.dim_fecha f ON f.fecha_key = v.fecha_key
GROUP BY ROLLUP (f.anio, f.mes)
ORDER BY f.anio, f.mes;

-- Consulta 2 (D1) Crecimiento interanual de cada mes (función de ventana LAG)
WITH m AS (
    SELECT f.anio, f.mes, SUM(v.importe) AS importe
    FROM gold.fact_venta v
    JOIN gold.dim_fecha f ON f.fecha_key = v.fecha_key
    GROUP BY f.anio, f.mes
)
SELECT anio, mes, importe,
       LAG(importe, 12) OVER (ORDER BY anio, mes) AS importe_anio_anterior,
       ROUND(100.0 * (importe - LAG(importe, 12) OVER (ORDER BY anio, mes)) / LAG(importe, 12) OVER (ORDER BY anio, mes), 1) AS crecimiento_pct
FROM m
ORDER BY anio, mes;

-- Consulta 3 (D2) Ranking de clientes y participación acumulada (RANK y SUM OVER: análisis de Pareto)
WITH c AS (
    SELECT cl.codigo, cl.ciudad, SUM(v.importe) AS importe
    FROM gold.fact_venta v
    JOIN gold.dim_cliente cl ON cl.cliente_key = v.cliente_key
    GROUP BY cl.codigo, cl.ciudad
)
SELECT RANK() OVER (ORDER BY importe DESC) AS puesto, codigo, ciudad, importe,
       ROUND(100.0 * SUM(importe) OVER (ORDER BY importe DESC ROWS UNBOUNDED PRECEDING) / SUM(importe) OVER (), 1) AS pct_acumulado
FROM c
ORDER BY puesto;

-- Consulta 4 (D2) Ventas por jerarquía de producto Línea > Familia > Categoría con subtotales (ROLLUP)
SELECT p.linea, p.familia, p.categoria, SUM(v.importe) AS importe, SUM(v.margen) AS margen
FROM gold.fact_venta v
JOIN gold.dim_producto p ON p.producto_key = v.producto_key
GROUP BY ROLLUP (p.linea, p.familia, p.categoria)
ORDER BY p.linea, p.familia, p.categoria;

-- Consulta 5 (D3) Días sin comprar de cada cliente y su posición (MAX y NTILE OVER)
SELECT cl.codigo, cl.ciudad,
       MAX(f.fecha) AS ultima_compra,
       DATEDIFF(DAY, MAX(f.fecha), '2026-11-30') AS dias_sin_comprar,
       NTILE(4) OVER (ORDER BY DATEDIFF(DAY, MAX(f.fecha), '2026-11-30') DESC) AS cuartil_riesgo
FROM gold.fact_venta v
JOIN gold.dim_cliente cl ON cl.cliente_key = v.cliente_key
JOIN gold.dim_fecha f    ON f.fecha_key = v.fecha_key
GROUP BY cl.codigo, cl.ciudad
ORDER BY dias_sin_comprar DESC;

-- C6 (D1) CRUCE DE LOS DOS HECHOS por sus dimensiones conformadas (fecha y producto):
--         unidades compradas vs vendidas por familia y año, con subtotales (CUBE)
WITH ventas AS (
    SELECT f.anio, p.familia, SUM(v.cantidad) AS vendidas, SUM(v.importe) AS importe_venta
    FROM gold.fact_venta v
    JOIN gold.dim_fecha f    ON f.fecha_key = v.fecha_key
    JOIN gold.dim_producto p ON p.producto_key = v.producto_key
    GROUP BY f.anio, p.familia
),
compras AS (
    SELECT f.anio, p.familia, SUM(k.cantidad) AS compradas, SUM(k.importe) AS importe_compra
    FROM gold.fact_compra k
    JOIN gold.dim_fecha f    ON f.fecha_key = k.fecha_key
    JOIN gold.dim_producto p ON p.producto_key = k.producto_key
    GROUP BY f.anio, p.familia
)
SELECT COALESCE(CAST(v.anio AS VARCHAR(4)), 'Total') AS anio,
       COALESCE(v.familia, 'Todas') AS familia,
       SUM(c.compradas) AS unidades_compradas, SUM(v.vendidas) AS unidades_vendidas,
       SUM(v.importe_venta) AS importe_venta, SUM(c.importe_compra) AS importe_compra
FROM ventas v
JOIN compras c ON c.anio = v.anio AND c.familia = v.familia
GROUP BY CUBE (v.anio, v.familia)
ORDER BY v.anio, v.familia;