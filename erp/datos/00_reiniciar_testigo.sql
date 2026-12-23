-- =====================================================================
-- 00_reiniciar_testigo.sql · MESA-221063706 (versión 2)
-- Borra TODAS las facturas del cliente "Testigo 221063706" (la testigo,
-- con la fila sucia 1, y FA-SUCIA-2), sin importar el número que les
-- asignó Dolibarr. Sirve para repetir la demostración del video.
-- El cliente y el "Producto testigo 3706" se conservan.
-- =====================================================================
USE dolibarr;

SET @soc = (SELECT rowid FROM llx_societe WHERE nom = 'Testigo 221063706');

-- 1) Ver qué se va a borrar
SELECT rowid, ref, datef, total_ttc FROM llx_facture WHERE fk_soc = @soc;

-- 2) Borrar líneas, datos extra, vínculos y facturas
DELETE FROM llx_facturedet WHERE fk_facture IN (SELECT rowid FROM llx_facture WHERE fk_soc = @soc);
DELETE FROM llx_facture_extrafields WHERE fk_object IN (SELECT rowid FROM llx_facture WHERE fk_soc = @soc);
DELETE FROM llx_element_element WHERE (sourcetype = 'facture' AND fk_source IN (SELECT rowid FROM llx_facture WHERE fk_soc = @soc)) OR (targettype = 'facture' AND fk_target IN (SELECT rowid FROM llx_facture WHERE fk_soc = @soc));
DELETE FROM llx_facture WHERE fk_soc = @soc;

-- 3) Comprobar (debe salir 0)
SELECT COUNT(*) AS facturas_testigo FROM llx_facture WHERE fk_soc = @soc;
