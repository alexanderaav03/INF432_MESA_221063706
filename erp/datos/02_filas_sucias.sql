
   -- Sucia 1: la misma venta testigo registrada otra vez (duplicado)
   -- Sucia 2: venta del cliente testigo con cantidad -7 (inválida)

-- 1) Factura testigo
SET @fac := (
    SELECT f.rowid
    FROM llx_facture f
    JOIN llx_societe s ON s.rowid = f.fk_soc
    WHERE s.nom = 'Testigo 221063706'
    ORDER BY f.rowid
    LIMIT 1
);

-- 2) Producto testigo
SET @prod := (
    SELECT rowid
    FROM llx_product
    WHERE ref = 'CAL-TESTIGO'
);

-- 3) Sucia 1: duplicado de la línea testigo (16 x 806 = 12896)
INSERT INTO llx_facturedet (fk_facture, fk_product, description, qty, subprice, tva_tx, total_ht, total_tva, total_ttc, product_type, rang)
VALUES (@fac, @prod, 'Fila sucia 1 - duplicado', 16, 806, 0, 12896, 0, 12896, 0, 2);

-- 4) Sucia 2: nueva factura del cliente testigo (-7 x 806 = -5642)
INSERT INTO llx_facture (ref, entity, type, fk_soc, datec, datef, date_valid, fk_statut, paye, total_ht, total_tva, total_ttc, fk_user_author)
SELECT 'FA-SUCIA-2', 1, 0, fk_soc, NOW(), '2025-07-28', NOW(), 1, 0, -5642, 0, -5642, 1 FROM llx_facture WHERE rowid = @fac;

SET @fac_sucia := LAST_INSERT_ID();

-- 5) Sucia 2: línea con cantidad negativa
INSERT INTO llx_facturedet (fk_facture, fk_product, description, qty, subprice, tva_tx, total_ht, total_tva, total_ttc, product_type, rang)
VALUES (@fac_sucia, @prod, 'Fila sucia 2 - cantidad invalida', -7, 806, 0, -5642, 0, -5642, 0, 1);

-- 6) Comprobación: deben verse 3 líneas
SELECT
    f.ref,
    f.datef,
    d.qty,
    d.subprice,
    d.total_ht,
    d.description
FROM llx_facturedet d
JOIN llx_facture f ON f.rowid = d.fk_facture
JOIN llx_societe s ON s.rowid = f.fk_soc
WHERE s.nom = 'Testigo 221063706'
ORDER BY f.rowid, d.rang;