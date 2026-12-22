/* Capa Plata: tipos correctos, nombres en español, valores estandarizados,
   duplicados eliminados con regla documentada y filas inválidas registradas con su motivo. */
USE INF432_MESA_221063706;
GO
DROP TABLE IF EXISTS silver.tercero, silver.producto, silver.venta, silver.compra, silver.feriado;
GO
CREATE TABLE silver.tercero (id_tercero INT PRIMARY KEY, 
                            codigo VARCHAR(50), 
                            nombre NVARCHAR(200), 
                            ciudad NVARCHAR(100), 
                            es_cliente BIT, 
                            es_proveedor BIT, 
                            fecha_creacion DATETIME2, 
                            fecha_modificacion DATETIME2, 
                            id_carga INT);
CREATE TABLE silver.producto (id_producto INT PRIMARY KEY, 
                              codigo VARCHAR(100), 
                              nombre NVARCHAR(200), 
                              precio_lista DECIMAL(18,2), 
                              costo DECIMAL(18,2), 
                              linea NVARCHAR(100), 
                              familia NVARCHAR(100), 
                              categoria NVARCHAR(100), 
                              fecha_modificacion DATETIME2, 
                              id_carga INT);
CREATE TABLE silver.venta (id_linea INT PRIMARY KEY, 
                           id_factura INT, 
                           referencia VARCHAR(100), 
                           fecha DATE, 
                           id_cliente INT, 
                           id_producto INT, 
                           cantidad DECIMAL(18,2), 
                           precio_unitario DECIMAL(18,2), 
                           importe DECIMAL(18,2), 
                           costo_unitario DECIMAL(18,2), 
                           fecha_modificacion DATETIME2, 
                           id_carga INT);

CREATE TABLE silver.compra (id_linea INT PRIMARY KEY, 
                            id_factura INT, 
                            referencia VARCHAR(100), 
                            fecha DATE, 
                            id_proveedor INT, 
                            id_producto INT, 
                            cantidad DECIMAL(18,2), 
                            costo_unitario DECIMAL(18,2), 
                            importe DECIMAL(18,2), 
                            fecha_modificacion DATETIME2, 
                            id_carga INT);
CREATE TABLE silver.feriado (fecha DATE PRIMARY KEY, 
                            nombre NVARCHAR(200), 
                            alcance VARCHAR(50), 
                            id_carga INT);
GO

CREATE OR ALTER PROCEDURE silver.usp_cargar_plata @id_carga INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @leidas INT, @ins INT, @inv INT, @dup INT;
    BEGIN TRY
        BEGIN TRAN;
        -- Re-ejecutable: si se repite la misma carga, se borra su registro anterior de Plata
        DELETE FROM control.rechazo WHERE id_carga = @id_carga;
        DELETE FROM control.bitacora WHERE id_carga = @id_carga AND etapa = 'PLATA';

        /* ---------- 1) TERCEROS (clientes y proveedores) ---------- */
        SELECT @leidas = COUNT(*) FROM bronze.llx_societe WHERE id_carga = @id_carga;
        MERGE silver.tercero AS d
        USING (
            SELECT TRY_CAST(rowid AS INT) AS id_tercero,
                   UPPER(TRIM(COALESCE(NULLIF(code_client, ''), code_fournisseur))) AS codigo,
                   TRIM(nom) AS nombre,
                   COALESCE(NULLIF(TRIM(town), ''), 'Sin ciudad') AS ciudad,
                   CAST(CASE WHEN client IN ('1', '3') THEN 1 ELSE 0 END AS BIT) AS es_cliente,
                   CAST(CASE WHEN fournisseur = '1' THEN 1 ELSE 0 END AS BIT) AS es_proveedor,
                   TRY_CAST(datec AS DATETIME2) AS fecha_creacion,
                   TRY_CAST(tms AS DATETIME2) AS fecha_modificacion
            FROM bronze.llx_societe
            WHERE id_carga = @id_carga
        ) AS o ON d.id_tercero = o.id_tercero
        WHEN MATCHED THEN UPDATE SET codigo = o.codigo, nombre = o.nombre, ciudad = o.ciudad, es_cliente = o.es_cliente, es_proveedor = o.es_proveedor, fecha_modificacion = o.fecha_modificacion, id_carga = @id_carga
        WHEN NOT MATCHED THEN INSERT (id_tercero, codigo, nombre, ciudad, es_cliente, es_proveedor, fecha_creacion, fecha_modificacion, id_carga) VALUES (o.id_tercero, o.codigo, o.nombre, o.ciudad, o.es_cliente, o.es_proveedor, o.fecha_creacion, o.fecha_modificacion, @id_carga);
        SET @ins = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'PLATA', 'tercero', @leidas, @ins);

        /* ---------- 2) PRODUCTOS con su jerarquía de categorías (Línea > Familia > Categoría) ---------- */
        SELECT @leidas = COUNT(*) FROM bronze.llx_product WHERE id_carga = @id_carga;
        WITH cat AS (
            SELECT TRY_CAST(rowid AS INT) AS id, TRY_CAST(fk_parent AS INT) AS padre, TRIM(label) AS nombre
            FROM bronze.llx_categorie
            WHERE id_carga = @id_carga AND type = '0'
        ),
        pc AS (
            SELECT TRY_CAST(fk_product AS INT) AS id_producto, MIN(TRY_CAST(fk_categorie AS INT)) AS id_cat
            FROM bronze.llx_categorie_product
            WHERE id_carga = @id_carga
            GROUP BY fk_product
        )
        MERGE silver.producto AS d
        USING (
            SELECT TRY_CAST(p.rowid AS INT) AS id_producto,
                   UPPER(TRIM(p.ref)) AS codigo,
                   TRIM(p.label) AS nombre,
                   CAST(TRY_CAST(p.price AS DECIMAL(18,4)) AS DECIMAL(18,2)) AS precio_lista,
                   CAST(TRY_CAST(p.cost_price AS DECIMAL(18,4)) AS DECIMAL(18,2)) AS costo,
                   COALESCE(c1.nombre, 'Sin categoría') AS linea,
                   COALESCE(c2.nombre, 'Sin categoría') AS familia,
                   COALESCE(c3.nombre, 'Sin categoría') AS categoria,
                   TRY_CAST(p.tms AS DATETIME2) AS fecha_modificacion
            FROM bronze.llx_product p
            LEFT JOIN pc ON pc.id_producto = TRY_CAST(p.rowid AS INT)
            LEFT JOIN cat c3 ON c3.id = pc.id_cat       -- nivel 3: Chinelas
            LEFT JOIN cat c2 ON c2.id = c3.padre        -- nivel 2: Sandalias
            LEFT JOIN cat c1 ON c1.id = c2.padre        -- nivel 1: Calzado
            WHERE p.id_carga = @id_carga
        ) AS o ON d.id_producto = o.id_producto
        WHEN MATCHED THEN UPDATE SET codigo = o.codigo, nombre = o.nombre, precio_lista = o.precio_lista, costo = o.costo, linea = o.linea, familia = o.familia, categoria = o.categoria, fecha_modificacion = o.fecha_modificacion, id_carga = @id_carga
        WHEN NOT MATCHED THEN INSERT (id_producto, codigo, nombre, precio_lista, costo, linea, familia, categoria, fecha_modificacion, id_carga) VALUES (o.id_producto, o.codigo, o.nombre, o.precio_lista, o.costo, o.linea, o.familia, o.categoria, o.fecha_modificacion, @id_carga);
        SET @ins = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'PLATA', 'producto', @leidas, @ins);

        /* ---------- 3) VENTAS (línea de factura + su cabecera) ---------- */
        SELECT TRY_CAST(d.rowid AS INT) AS id_linea,
               TRY_CAST(d.fk_facture AS INT) AS id_factura,
               TRIM(f.ref) AS referencia,
               TRY_CAST(f.datef AS DATE) AS fecha,
               TRY_CAST(f.fk_soc AS INT) AS id_cliente,
               TRY_CAST(d.fk_product AS INT) AS id_producto,
               CAST(TRY_CAST(d.qty AS DECIMAL(18,4)) AS DECIMAL(18,2)) AS cantidad,
               CAST(TRY_CAST(d.subprice AS DECIMAL(18,4)) AS DECIMAL(18,2)) AS precio_unitario,
               CAST(TRY_CAST(d.buy_price_ht AS DECIMAL(18,4)) AS DECIMAL(18,2)) AS costo_unitario,
               TRY_CAST(d.tms AS DATETIME2) AS fecha_modificacion,
               TRY_CAST(f.fk_statut AS INT) AS estado
        INTO #venta
        FROM bronze.llx_facturedet d
        JOIN bronze.llx_facture f ON f.rowid = d.fk_facture AND f.id_carga = d.id_carga
        WHERE d.id_carga = @id_carga;
        SET @leidas = @@ROWCOUNT;

        -- 3a) REGLA DE VALIDEZ: fecha y producto obligatorios, cantidad > 0, precio >= 0, factura validada
        INSERT INTO control.rechazo (id_carga, tabla, clave_origen, tipo, motivo)
        SELECT @id_carga, 'venta', CONCAT('linea ', id_linea, ' / ', referencia), 'INVALIDO',
               CASE WHEN fecha IS NULL THEN 'Fecha de factura no válida'
                    WHEN id_producto IS NULL THEN 'Línea sin producto'
                    WHEN cantidad IS NULL OR cantidad <= 0 THEN CONCAT('Cantidad no válida (', cantidad, '): debe ser mayor a cero')
                    WHEN precio_unitario IS NULL OR precio_unitario < 0 THEN 'Precio unitario no válido'
                    ELSE 'Factura en borrador (no validada)' END
        FROM #venta
        WHERE fecha IS NULL OR id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR precio_unitario IS NULL OR precio_unitario < 0 OR estado = 0;
        SET @inv = @@ROWCOUNT;
        DELETE FROM #venta WHERE fecha IS NULL OR id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR precio_unitario IS NULL OR precio_unitario < 0 OR estado = 0;

        -- 3b) REGLA DE DUPLICADO: misma factura + producto + cantidad + precio = misma venta; se conserva la primera línea
        WITH x AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY id_factura, id_producto, cantidad, precio_unitario ORDER BY id_linea) AS n FROM #venta)
        INSERT INTO control.rechazo (id_carga, tabla, clave_origen, tipo, motivo)
        SELECT @id_carga, 'venta', CONCAT('linea ', id_linea, ' / ', referencia), 'DUPLICADO', 'Línea repetida: misma factura, producto, cantidad y precio (se conserva la primera)'
        FROM x WHERE n > 1;
        SET @dup = @@ROWCOUNT;
        WITH x AS (SELECT *, ROW_NUMBER() OVER (PARTITION BY id_factura, id_producto, cantidad, precio_unitario ORDER BY id_linea) AS n FROM #venta)
        DELETE FROM x WHERE n > 1;

        MERGE silver.venta AS d
        USING #venta AS o ON d.id_linea = o.id_linea
        WHEN MATCHED THEN UPDATE SET id_factura = o.id_factura, referencia = o.referencia, fecha = o.fecha, id_cliente = o.id_cliente, id_producto = o.id_producto, cantidad = o.cantidad, precio_unitario = o.precio_unitario, importe = o.cantidad * o.precio_unitario, costo_unitario = o.costo_unitario, fecha_modificacion = o.fecha_modificacion, id_carga = @id_carga
        WHEN NOT MATCHED THEN INSERT (id_linea, id_factura, referencia, fecha, id_cliente, id_producto, cantidad, precio_unitario, importe, costo_unitario, fecha_modificacion, id_carga) VALUES (o.id_linea, o.id_factura, o.referencia, o.fecha, o.id_cliente, o.id_producto, o.cantidad, o.precio_unitario, o.cantidad * o.precio_unitario, o.costo_unitario, o.fecha_modificacion, @id_carga);
        SET @ins = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas, filas_rechazadas) VALUES (@id_carga, 'PLATA', 'venta', @leidas, @ins, @inv + @dup);

        /* ---------- 4) COMPRAS (mismas reglas) ---------- */
        SELECT TRY_CAST(d.rowid AS INT) AS id_linea,
               TRY_CAST(d.fk_facture_fourn AS INT) AS id_factura,
               TRIM(f.ref) AS referencia,
               TRY_CAST(f.datef AS DATE) AS fecha,
               TRY_CAST(f.fk_soc AS INT) AS id_proveedor,
               TRY_CAST(d.fk_product AS INT) AS id_producto,
               CAST(TRY_CAST(d.qty AS DECIMAL(18,4)) AS DECIMAL(18,2)) AS cantidad,
               CAST(TRY_CAST(d.pu_ht AS DECIMAL(18,4)) AS DECIMAL(18,2)) AS costo_unitario,
               TRY_CAST(d.tms AS DATETIME2) AS fecha_modificacion
        INTO #compra
        FROM bronze.llx_facture_fourn_det d
        JOIN bronze.llx_facture_fourn f ON f.rowid = d.fk_facture_fourn AND f.id_carga = d.id_carga
        WHERE d.id_carga = @id_carga;
        SET @leidas = @@ROWCOUNT;

        INSERT INTO control.rechazo (id_carga, tabla, clave_origen, tipo, motivo)
        SELECT @id_carga, 'compra', CONCAT('linea ', id_linea, ' / ', referencia), 'INVALIDO', 'Fecha, producto, cantidad o costo no válidos'
        FROM #compra
        WHERE fecha IS NULL OR id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR costo_unitario IS NULL OR costo_unitario < 0;
        SET @inv = @@ROWCOUNT;
        DELETE FROM #compra WHERE fecha IS NULL OR id_producto IS NULL OR cantidad IS NULL OR cantidad <= 0 OR costo_unitario IS NULL OR costo_unitario < 0;

        MERGE silver.compra AS d
        USING #compra AS o ON d.id_linea = o.id_linea
        WHEN MATCHED THEN UPDATE SET id_factura = o.id_factura, referencia = o.referencia, fecha = o.fecha, id_proveedor = o.id_proveedor, id_producto = o.id_producto, cantidad = o.cantidad, costo_unitario = o.costo_unitario, importe = o.cantidad * o.costo_unitario, fecha_modificacion = o.fecha_modificacion, id_carga = @id_carga
        WHEN NOT MATCHED THEN INSERT (id_linea, id_factura, referencia, fecha, id_proveedor, id_producto, cantidad, costo_unitario, importe, fecha_modificacion, id_carga) VALUES (o.id_linea, o.id_factura, o.referencia, o.fecha, o.id_proveedor, o.id_producto, o.cantidad, o.costo_unitario, o.cantidad * o.costo_unitario, o.fecha_modificacion, @id_carga);
        SET @ins = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas, filas_rechazadas) VALUES (@id_carga, 'PLATA', 'compra', @leidas, @ins, @inv);

        /* ---------- 5) FERIADOS (fuente externa) ---------- */
        SELECT @leidas = COUNT(*) FROM bronze.feriados WHERE id_carga = @id_carga;
        MERGE silver.feriado AS d
        USING (
            SELECT TRY_CAST(fecha AS DATE) AS fecha, MAX(TRIM(nombre)) AS nombre, MAX(TRIM(alcance)) AS alcance
            FROM bronze.feriados
            WHERE id_carga = @id_carga AND TRY_CAST(fecha AS DATE) IS NOT NULL
            GROUP BY TRY_CAST(fecha AS DATE)
        ) AS o ON d.fecha = o.fecha
        WHEN MATCHED THEN UPDATE SET nombre = o.nombre, alcance = o.alcance, id_carga = @id_carga
        WHEN NOT MATCHED THEN INSERT (fecha, nombre, alcance, id_carga) VALUES (o.fecha, o.nombre, o.alcance, @id_carga);
        SET @ins = @@ROWCOUNT;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'PLATA', 'feriado', @leidas, @ins);

        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        INSERT INTO control.bitacora (id_carga, etapa, tabla, estado, mensaje) VALUES (@id_carga, 'PLATA', '-', 'ERROR', ERROR_MESSAGE());
        THROW;
    END CATCH
END;
GO