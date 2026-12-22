-- =====================================================================
-- 00_reiniciar_testigo.sql · MESA-221063706
-- Borra la factura testigo (IN2507-0001, incluida la fila sucia 1 duplicada)
-- y la factura FA-SUCIA-2 (fila sucia 2), para volver a crearlas en el video.
-- El cliente "Testigo 221063706" y el "Producto testigo 3706" se conservan.
-- =====================================================================
USE dolibarr;

-- 1) Ver qué se va a borrar (debe mostrar 2 facturas)
SELECT rowid, ref, datef, total_ttc FROM llx_facture WHERE ref IN ('IN2507-0001', 'FA-SUCIA-2');

-- 2) Borrar las líneas de esas facturas
DELETE FROM llx_facturedet WHERE fk_facture IN (SELECT rowid FROM llx_facture WHERE ref IN ('IN2507-0001', 'FA-SUCIA-2'));

-- 3) Borrar los datos que dependen de las facturas (campos extra y vínculos)
DELETE FROM llx_facture_extrafields WHERE fk_object IN (SELECT rowid FROM llx_facture WHERE ref IN ('IN2507-0001', 'FA-SUCIA-2'));
DELETE FROM llx_element_element WHERE (sourcetype = 'facture' AND fk_source IN (SELECT rowid FROM llx_facture WHERE ref IN ('IN2507-0001', 'FA-SUCIA-2'))) OR (targettype = 'facture' AND fk_target IN (SELECT rowid FROM llx_facture WHERE ref IN ('IN2507-0001', 'FA-SUCIA-2')));

-- 4) Borrar las facturas
DELETE FROM llx_facture WHERE ref IN ('IN2507-0001', 'FA-SUCIA-2');

-- 5) Comprobar (debe salir 0)
SELECT COUNT(*) AS facturas_testigo FROM llx_facture f JOIN llx_societe s ON s.rowid = f.fk_soc WHERE s.nom = 'Testigo 221063706';