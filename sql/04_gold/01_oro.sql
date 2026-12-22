/* Capa Oro: constelación con 2 hechos (venta y compra) 
   y 5 dimensiones */
USE INF432_MESA_221063706;
GO
DROP TABLE IF EXISTS gold.fact_venta, gold.fact_compra;
DROP TABLE IF EXISTS gold.dim_fecha, gold.dim_cliente, gold.dim_proveedor, gold.dim_producto, gold.dim_ciudad;
GO

/* ===================== DIMENSIONES ===================== */
-- dim_fecha: generada (no viene del ERP), con feriados de la fuente externa
CREATE TABLE gold.dim_fecha (
    fecha_key  INT PRIMARY KEY,          -- aaaammdd
    fecha  DATE NOT NULL,
    anio INT,
    trimestre INT,
    mes INT,
    nombre_mes VARCHAR(15), 
    anio_mes CHAR(7),
    semana  INT, 
    dia INT, 
    dia_semana INT, 
    nombre_dia VARCHAR(12),
    es_fin_semana  BIT,
    es_feriado BIT, 
    nombre_feriado NVARCHAR(200)
);

CREATE TABLE gold.dim_ciudad (
    ciudad_key INT IDENTITY(1,1) PRIMARY KEY,
    ciudad  NVARCHAR(100) NOT NULL,
    departamento  NVARCHAR(50)
);

CREATE TABLE gold.dim_cliente (
    cliente_key INT IDENTITY(1,1) PRIMARY KEY,   -- clave sustituta
    id_cliente  INT NOT NULL,                    -- clave de negocio (rowid del ERP)
    codigo VARCHAR(50), 
    nombre NVARCHAR(200), 
    ciudad NVARCHAR(100), 
    fecha_alta DATE
);

CREATE TABLE gold.dim_proveedor (
    proveedor_key  INT IDENTITY(1,1) PRIMARY KEY,
    id_proveedor   INT NOT NULL,
    codigo VARCHAR(50), 
    nombre NVARCHAR(200), 
    ciudad NVARCHAR(100)
);

-- dim_producto: SCD tipo 2 en precio_lista, familia y categoría (guarda el historial)
CREATE TABLE gold.dim_producto (
    producto_key   INT IDENTITY(1,1) PRIMARY KEY,
    id_producto    INT NOT NULL,
    codigo VARCHAR(100), 
    nombre NVARCHAR(200),
    linea  NVARCHAR(100), 
    familia NVARCHAR(100), 
    categoria NVARCHAR(100),   -- jerarquía (consigna 6)
    precio_lista   DECIMAL(18,2), 
    costo DECIMAL(18,2),
    fecha_inicio   DATE NOT NULL, 
    fecha_fin DATE NOT NULL,   -- vigencia
    es_actual BIT NOT NULL, -- marca de versión actual
    version INT NOT NULL
);
CREATE UNIQUE INDEX UX_dim_producto_actual 
ON gold.dim_producto (id_producto) WHERE es_actual = 1;

-- Miembros desconocidos (-1)
SET IDENTITY_INSERT gold.dim_ciudad ON;
INSERT INTO gold.dim_ciudad (ciudad_key, ciudad, departamento) VALUES (-1, 'Desconocida', 'Desconocido');
SET IDENTITY_INSERT gold.dim_ciudad OFF;
SET IDENTITY_INSERT gold.dim_cliente ON;
INSERT INTO gold.dim_cliente (cliente_key, id_cliente, codigo, nombre, ciudad) VALUES (-1, -1, 'N/D', 'Cliente desconocido', 'Desconocida');
SET IDENTITY_INSERT gold.dim_cliente OFF;
SET IDENTITY_INSERT gold.dim_proveedor ON;
INSERT INTO gold.dim_proveedor (proveedor_key, id_proveedor, codigo, nombre, ciudad) VALUES (-1, -1, 'N/D', 'Proveedor desconocido', 'Desconocida');
SET IDENTITY_INSERT gold.dim_proveedor OFF;
SET IDENTITY_INSERT gold.dim_producto ON;
INSERT INTO gold.dim_producto (producto_key, id_producto, codigo, nombre, linea, familia, categoria, precio_lista, costo, fecha_inicio, fecha_fin, es_actual, version) VALUES (-1, -1, 'N/D', 'Producto desconocido', 'Sin categoría', 'Sin categoría', 'Sin categoría', 0, 0, '1900-01-01', '9999-12-31', 1, 1);
SET IDENTITY_INSERT gold.dim_producto OFF;
INSERT INTO gold.dim_fecha (fecha_key, fecha, anio, trimestre, mes, nombre_mes, anio_mes, semana, dia, dia_semana, nombre_dia, es_fin_semana, es_feriado, nombre_feriado) VALUES (-1, '1900-01-01', 1900, 1, 1, 'Desconocido', '1900-01', 1, 1, 1, 'Desconocido', 0, 0, NULL);
GO

/* ===================== HECHOS ===================== */
-- fact_venta · grano: una línea de factura de venta del ERP
CREATE TABLE gold.fact_venta (
    id_linea        INT PRIMARY KEY,                  -- dimensión degenerada (línea del ERP)
    referencia      VARCHAR(100),                     -- número de factura
    fecha_key       INT NOT NULL REFERENCES gold.dim_fecha(fecha_key),
    cliente_key     INT NOT NULL REFERENCES gold.dim_cliente(cliente_key),
    producto_key    INT NOT NULL REFERENCES gold.dim_producto(producto_key),
    ciudad_key      INT NOT NULL REFERENCES gold.dim_ciudad(ciudad_key),
    cantidad        DECIMAL(18,2), 
    precio_unitario DECIMAL(18,2), 
    importe DECIMAL(18,2),
    costo  DECIMAL(18,2), 
    margen DECIMAL(18,2)
);
CREATE INDEX IX_fact_venta_fecha    ON gold.fact_venta (fecha_key);
CREATE INDEX IX_fact_venta_producto ON gold.fact_venta (producto_key);
CREATE INDEX IX_fact_venta_cliente  ON gold.fact_venta (cliente_key);

-- fact_compra · grano: una línea de factura de compra a proveedor
CREATE TABLE gold.fact_compra (
    id_linea        INT PRIMARY KEY,
    referencia      VARCHAR(100),
    fecha_key       INT NOT NULL REFERENCES gold.dim_fecha(fecha_key),
    proveedor_key   INT NOT NULL REFERENCES gold.dim_proveedor(proveedor_key),
    producto_key    INT NOT NULL REFERENCES gold.dim_producto(producto_key),
    ciudad_key      INT NOT NULL REFERENCES gold.dim_ciudad(ciudad_key),
    cantidad        DECIMAL(18,2), 
    costo_unitario DECIMAL(18,2), 
    importe DECIMAL(18,2)
);
CREATE INDEX IX_fact_compra_fecha    ON gold.fact_compra (fecha_key);
CREATE INDEX IX_fact_compra_producto ON gold.fact_compra (producto_key);
GO

/* ===================== PROCEDIMIENTO DE CARGA (re-ejecutable) ===================== */
CREATE OR ALTER PROCEDURE gold.usp_cargar_oro @id_carga INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n INT, @hoy DATE = CAST(GETDATE() AS DATE);
    BEGIN TRY
        BEGIN TRAN;
        DELETE FROM control.bitacora WHERE id_carga = @id_carga AND etapa = 'ORO';

        -- 1) dim_fecha generada: un día por fila desde 2022-12-01 hasta 2026-12-31
        INSERT INTO gold.dim_fecha (fecha_key, fecha, anio, trimestre, mes, nombre_mes, anio_mes, semana, dia, dia_semana, nombre_dia, es_fin_semana, es_feriado, nombre_feriado)
        SELECT YEAR(d) * 10000 + MONTH(d) * 100 + DAY(d), d, YEAR(d), DATEPART(QUARTER, d), MONTH(d),
               CHOOSE(MONTH(d), 'Enero','Febrero','Marzo','Abril','Mayo','Junio','Julio','Agosto','Septiembre','Octubre','Noviembre','Diciembre'),
               CONVERT(CHAR(7), d, 126), DATEPART(ISO_WEEK, d), DAY(d), (DATEPART(WEEKDAY, d) + @@DATEFIRST - 2) % 7 + 1,
               CHOOSE((DATEPART(WEEKDAY, d) + @@DATEFIRST - 2) % 7 + 1, 'Lunes','Martes','Miércoles','Jueves','Viernes','Sábado','Domingo'),
               CASE WHEN (DATEPART(WEEKDAY, d) + @@DATEFIRST - 2) % 7 + 1 >= 6 THEN 1 ELSE 0 END, 0, NULL
        FROM (SELECT DATEADD(DAY, value, '2022-12-01') AS d FROM GENERATE_SERIES(0, DATEDIFF(DAY, '2022-12-01', '2026-12-31'))) AS g
        WHERE NOT EXISTS (SELECT 1 FROM gold.dim_fecha f WHERE f.fecha = g.d);
                SET @n = @@ROWCOUNT;   -- fechas nuevas insertadas en dim_fecha
        UPDATE f SET es_feriado = 1, nombre_feriado = s.nombre FROM gold.dim_fecha f JOIN silver.feriado s ON s.fecha = f.fecha;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas, mensaje) VALUES (@id_carga, 'ORO', 'dim_fecha', (SELECT COUNT(*) FROM gold.dim_fecha), @n, CONCAT('Feriados marcados: ', (SELECT COUNT(*) FROM gold.dim_fecha WHERE es_feriado = 1)));
        
        
        -- 2) dim_ciudad (conformada: ciudad del cliente y del proveedor)
        INSERT INTO gold.dim_ciudad (ciudad, departamento)
        SELECT DISTINCT t.ciudad,
               CASE WHEN t.ciudad IN ('Santa Cruz de la Sierra','Montero','Warnes','Cotoca','La Guardia') THEN 'Santa Cruz'
                    WHEN t.ciudad = 'Cochabamba' THEN 'Cochabamba' WHEN t.ciudad = 'Trinidad' THEN 'Beni' ELSE 'Otro' END
        FROM silver.tercero t
        WHERE NOT EXISTS (SELECT 1 FROM gold.dim_ciudad c WHERE c.ciudad = t.ciudad);
        SET @n = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'ORO', 'dim_ciudad', (SELECT COUNT(DISTINCT ciudad) FROM silver.tercero), @n);

        -- 3) dim_cliente (SCD 1: se sobrescriben los cambios)
        MERGE gold.dim_cliente AS d
        USING (SELECT id_tercero, codigo, nombre, ciudad, CAST(fecha_creacion AS DATE) AS fecha_alta FROM silver.tercero WHERE es_cliente = 1) AS o
        ON d.id_cliente = o.id_tercero
        WHEN MATCHED THEN UPDATE SET codigo = o.codigo, nombre = o.nombre, ciudad = o.ciudad
        WHEN NOT MATCHED THEN INSERT (id_cliente, codigo, nombre, ciudad, fecha_alta) VALUES (o.id_tercero, o.codigo, o.nombre, o.ciudad, o.fecha_alta);
        SET @n = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'ORO', 'dim_cliente', (SELECT COUNT(*) FROM silver.tercero WHERE es_cliente = 1), @n);

        -- 4) dim_proveedor (SCD 1)
        MERGE gold.dim_proveedor AS d
        USING (SELECT id_tercero, codigo, nombre, ciudad FROM silver.tercero WHERE es_proveedor = 1) AS o
        ON d.id_proveedor = o.id_tercero
        WHEN MATCHED THEN UPDATE SET codigo = o.codigo, nombre = o.nombre, ciudad = o.ciudad
        WHEN NOT MATCHED THEN INSERT (id_proveedor, codigo, nombre, ciudad) VALUES (o.id_tercero, o.codigo, o.nombre, o.ciudad);
        SET @n = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'ORO', 'dim_proveedor', (SELECT COUNT(*) FROM silver.tercero WHERE es_proveedor = 1), @n);

        -- 5) dim_producto · SCD TIPO 2
        -- 5a) cerrar la versión actual si cambió el precio de lista, la familia o la categoría
        UPDATE d SET fecha_fin = DATEADD(DAY, -1, @hoy), es_actual = 0
        FROM gold.dim_producto d
        JOIN silver.producto s ON s.id_producto = d.id_producto
        WHERE d.es_actual = 1 AND (d.precio_lista <> s.precio_lista OR d.familia <> s.familia OR d.categoria <> s.categoria);
        -- 5b) insertar versión nueva (o la primera) para los productos sin versión actual
        INSERT INTO gold.dim_producto (id_producto, codigo, nombre, linea, familia, categoria, precio_lista, costo, fecha_inicio, fecha_fin, es_actual, version)
        SELECT s.id_producto, s.codigo, s.nombre, s.linea, s.familia, s.categoria, s.precio_lista, s.costo,
               CASE WHEN v.ultima IS NULL THEN '1900-01-01' ELSE @hoy END, '9999-12-31', 1, ISNULL(v.ultima, 0) + 1
        FROM silver.producto s
        OUTER APPLY (SELECT MAX(version) AS ultima FROM gold.dim_producto d WHERE d.id_producto = s.id_producto) v
        WHERE NOT EXISTS (SELECT 1 FROM gold.dim_producto d WHERE d.id_producto = s.id_producto AND d.es_actual = 1);
        SET @n = @@ROWCOUNT;
        -- 5c) atributos SCD 1 (nombre, código, costo) se actualizan en la versión actual
        UPDATE d SET nombre = s.nombre, codigo = s.codigo, costo = s.costo, linea = s.linea
        FROM gold.dim_producto d JOIN silver.producto s ON s.id_producto = d.id_producto
        WHERE d.es_actual = 1;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'ORO', 'dim_producto', (SELECT COUNT(*) FROM silver.producto), @n);

        -- 6) fact_venta: búsqueda de claves sustitutas (la versión del producto vigente en la fecha de la venta)
        MERGE gold.fact_venta AS d
        USING (
            SELECT v.id_linea, v.referencia,
                   ISNULL(f.fecha_key, -1) AS fecha_key,
                   ISNULL(c.cliente_key, -1) AS cliente_key,
                   ISNULL(p.producto_key, -1) AS producto_key,
                   ISNULL(ci.ciudad_key, -1) AS ciudad_key,
                   v.cantidad, v.precio_unitario, v.importe,
                   v.cantidad * v.costo_unitario AS costo,
                   v.importe - v.cantidad * v.costo_unitario AS margen
            FROM silver.venta v
            LEFT JOIN gold.dim_fecha f     ON f.fecha = v.fecha
            LEFT JOIN gold.dim_cliente c   ON c.id_cliente = v.id_cliente
            LEFT JOIN gold.dim_producto p  ON p.id_producto = v.id_producto AND v.fecha BETWEEN p.fecha_inicio AND p.fecha_fin
            LEFT JOIN gold.dim_ciudad ci   ON ci.ciudad = c.ciudad
        ) AS o ON d.id_linea = o.id_linea
        WHEN MATCHED THEN UPDATE SET referencia = o.referencia, fecha_key = o.fecha_key, cliente_key = o.cliente_key, producto_key = o.producto_key, ciudad_key = o.ciudad_key, cantidad = o.cantidad, precio_unitario = o.precio_unitario, importe = o.importe, costo = o.costo, margen = o.margen
        WHEN NOT MATCHED THEN INSERT (id_linea, referencia, fecha_key, cliente_key, producto_key, ciudad_key, cantidad, precio_unitario, importe, costo, margen) VALUES (o.id_linea, o.referencia, o.fecha_key, o.cliente_key, o.producto_key, o.ciudad_key, o.cantidad, o.precio_unitario, o.importe, o.costo, o.margen);
        SET @n = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas, mensaje) VALUES (@id_carga, 'ORO', 'fact_venta', (SELECT COUNT(*) FROM silver.venta), @n,
               CONCAT('Importe Plata=', (SELECT SUM(importe) FROM silver.venta), ' | Importe Oro=', (SELECT SUM(importe) FROM gold.fact_venta)));

        -- 7) fact_compra
        MERGE gold.fact_compra AS d
        USING (
            SELECT k.id_linea, k.referencia,
                   ISNULL(f.fecha_key, -1) AS fecha_key,
                   ISNULL(pr.proveedor_key, -1) AS proveedor_key,
                   ISNULL(p.producto_key, -1) AS producto_key,
                   ISNULL(ci.ciudad_key, -1) AS ciudad_key,
                   k.cantidad, k.costo_unitario, k.importe
            FROM silver.compra k
            LEFT JOIN gold.dim_fecha f      ON f.fecha = k.fecha
            LEFT JOIN gold.dim_proveedor pr ON pr.id_proveedor = k.id_proveedor
            LEFT JOIN gold.dim_producto p   ON p.id_producto = k.id_producto AND k.fecha BETWEEN p.fecha_inicio AND p.fecha_fin
            LEFT JOIN gold.dim_ciudad ci    ON ci.ciudad = pr.ciudad
        ) AS o ON d.id_linea = o.id_linea
        WHEN MATCHED THEN UPDATE SET referencia = o.referencia, fecha_key = o.fecha_key, proveedor_key = o.proveedor_key, producto_key = o.producto_key, ciudad_key = o.ciudad_key, cantidad = o.cantidad, costo_unitario = o.costo_unitario, importe = o.importe
        WHEN NOT MATCHED THEN INSERT (id_linea, referencia, fecha_key, proveedor_key, producto_key, ciudad_key, cantidad, costo_unitario, importe) VALUES (o.id_linea, o.referencia, o.fecha_key, o.proveedor_key, o.producto_key, o.ciudad_key, o.cantidad, o.costo_unitario, o.importe);
        SET @n = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'ORO', 'fact_compra', (SELECT COUNT(*) FROM silver.compra), @n);

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, estado, mensaje) VALUES (@id_carga, 'ORO', '-', 'ERROR', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO