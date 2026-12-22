/*Capa Bronce: copia sin cambios de cada 
tabla extraída; todo como texto */
USE INF432_MESA_221063706;
GO
DROP TABLE IF EXISTS bronze.llx_societe, bronze.llx_product, bronze.llx_categorie, bronze.llx_categorie_product,
    bronze.llx_facture, bronze.llx_facturedet, bronze.llx_facture_fourn, bronze.llx_facture_fourn_det, bronze.feriados;
GO
CREATE TABLE bronze.llx_societe (rowid NVARCHAR(50), nom NVARCHAR(200), client NVARCHAR(10), fournisseur NVARCHAR(10), code_client NVARCHAR(50), code_fournisseur NVARCHAR(50), town NVARCHAR(100), status NVARCHAR(10), datec NVARCHAR(30), tms NVARCHAR(30), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.llx_product (rowid NVARCHAR(50), ref NVARCHAR(100), label NVARCHAR(200), price NVARCHAR(50), cost_price NVARCHAR(50), fk_product_type NVARCHAR(10), tosell NVARCHAR(10), datec NVARCHAR(30), tms NVARCHAR(30), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.llx_categorie (rowid NVARCHAR(50), fk_parent NVARCHAR(50), label NVARCHAR(200), type NVARCHAR(10), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.llx_categorie_product (fk_categorie NVARCHAR(50), fk_product NVARCHAR(50), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.llx_facture (rowid NVARCHAR(50), ref NVARCHAR(100), fk_soc NVARCHAR(50), datef NVARCHAR(30), fk_statut NVARCHAR(10), total_ht NVARCHAR(50), datec NVARCHAR(30), tms NVARCHAR(30), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.llx_facturedet (rowid NVARCHAR(50), fk_facture NVARCHAR(50), fk_product NVARCHAR(50), qty NVARCHAR(50), subprice NVARCHAR(50), total_ht NVARCHAR(50), buy_price_ht NVARCHAR(50), description NVARCHAR(400), tms NVARCHAR(30), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.llx_facture_fourn (rowid NVARCHAR(50), ref NVARCHAR(100), fk_soc NVARCHAR(50), datef NVARCHAR(30), fk_statut NVARCHAR(10), total_ht NVARCHAR(50), datec NVARCHAR(30), tms NVARCHAR(30), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.llx_facture_fourn_det (rowid NVARCHAR(50), fk_facture_fourn NVARCHAR(50), fk_product NVARCHAR(50), qty NVARCHAR(50), pu_ht NVARCHAR(50), total_ht NVARCHAR(50), tms NVARCHAR(30), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
CREATE TABLE bronze.feriados (fecha NVARCHAR(30), nombre NVARCHAR(200), alcance NVARCHAR(50), id_carga INT, fecha_extraccion DATETIME2 DEFAULT SYSDATETIME());
GO

/* Copia stage → bronze sin transformar: solo convierte a texto y agrega id_carga.
   Re-ejecutable: Bronce es histórico (cada carga se agrega con su id_carga). */
CREATE OR ALTER PROCEDURE bronze.usp_cargar_bronce @id_carga INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @n INT;
    BEGIN TRY
        INSERT INTO bronze.llx_societe (rowid, nom, client, fournisseur, code_client, code_fournisseur, town, status, datec, tms, id_carga)
        SELECT rowid, nom, client, fournisseur, code_client, code_fournisseur, town, status, CONVERT(NVARCHAR(30), datec, 121), CONVERT(NVARCHAR(30), tms, 121), @id_carga FROM stage.llx_societe;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_societe', @n, @n);

        INSERT INTO bronze.llx_product (rowid, ref, label, price, cost_price, fk_product_type, tosell, datec, tms, id_carga)
        SELECT rowid, ref, label, price, cost_price, fk_product_type, tosell, CONVERT(NVARCHAR(30), datec, 121), CONVERT(NVARCHAR(30), tms, 121), @id_carga FROM stage.llx_product;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_product', @n, @n);

        INSERT INTO bronze.llx_categorie (rowid, fk_parent, label, type, id_carga)
        SELECT rowid, fk_parent, label, type, @id_carga FROM stage.llx_categorie;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_categorie', @n, @n);

        INSERT INTO bronze.llx_categorie_product (fk_categorie, fk_product, id_carga)
        SELECT fk_categorie, fk_product, @id_carga FROM stage.llx_categorie_product;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_categorie_product', @n, @n);

        INSERT INTO bronze.llx_facture (rowid, ref, fk_soc, datef, fk_statut, total_ht, datec, tms, id_carga)
        SELECT rowid, ref, fk_soc, CONVERT(NVARCHAR(30), datef, 121), fk_statut, total_ht, CONVERT(NVARCHAR(30), datec, 121), CONVERT(NVARCHAR(30), tms, 121), @id_carga FROM stage.llx_facture;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_facture', @n, @n);

        INSERT INTO bronze.llx_facturedet (rowid, fk_facture, fk_product, qty, subprice, total_ht, buy_price_ht, description, tms, id_carga)
        SELECT rowid, fk_facture, fk_product, qty, subprice, total_ht, buy_price_ht, description, CONVERT(NVARCHAR(30), tms, 121), @id_carga FROM stage.llx_facturedet;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_facturedet', @n, @n);

        INSERT INTO bronze.llx_facture_fourn (rowid, ref, fk_soc, datef, fk_statut, total_ht, datec, tms, id_carga)
        SELECT rowid, ref, fk_soc, CONVERT(NVARCHAR(30), datef, 121), fk_statut, total_ht, CONVERT(NVARCHAR(30), datec, 121), CONVERT(NVARCHAR(30), tms, 121), @id_carga FROM stage.llx_facture_fourn;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_facture_fourn', @n, @n);

        INSERT INTO bronze.llx_facture_fourn_det (rowid, fk_facture_fourn, fk_product, qty, pu_ht, total_ht, tms, id_carga)
        SELECT rowid, fk_facture_fourn, fk_product, qty, pu_ht, total_ht, CONVERT(NVARCHAR(30), tms, 121), @id_carga FROM stage.llx_facture_fourn_det;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'llx_facture_fourn_det', @n, @n);

        INSERT INTO bronze.feriados (fecha, nombre, alcance, id_carga)
        SELECT fecha, nombre, alcance, @id_carga FROM stage.feriados;
        SET @n = @@ROWCOUNT; INSERT INTO control.bitacora (id_carga, etapa, tabla, filas_leidas, filas_insertadas) VALUES (@id_carga, 'BRONCE', 'feriados', @n, @n);
    END TRY
    BEGIN CATCH
        INSERT INTO control.bitacora (id_carga, etapa, tabla, estado, mensaje) VALUES (@id_carga, 'BRONCE', '-', 'ERROR', ERROR_MESSAGE());
        THROW;   -- detiene la carga: las etapas siguientes no se ejecutan
    END CATCH
END;
GO