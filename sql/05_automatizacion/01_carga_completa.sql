/* Orquesta la carga: Bronce → Plata → Oro.
   Si una etapa falla: registra el error en control.carga 
   y NO ejecuta las siguientes. */
USE INF432_MESA_221063706;
GO
CREATE OR ALTER PROCEDURE control.usp_carga_completa @id_carga INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @id_carga IS NULL
        SELECT @id_carga = MAX(id_carga) FROM control.carga;

    BEGIN TRY
        EXEC bronze.usp_cargar_bronce @id_carga;   -- etapa 1
        EXEC silver.usp_cargar_plata  @id_carga;   -- etapa 2 (solo si la 1 terminó bien)
        EXEC gold.usp_cargar_oro      @id_carga;   -- etapa 3 (solo si la 2 terminó bien)
        UPDATE control.carga SET fin = SYSDATETIME(), estado = 'OK', mensaje = 'Bronce -> Plata -> Oro completado' WHERE id_carga = @id_carga;
    END TRY
    BEGIN CATCH
        UPDATE control.carga SET fin = SYSDATETIME(), estado = 'ERROR', mensaje = ERROR_MESSAGE() WHERE id_carga = @id_carga;
        THROW;
    END CATCH
END;
GO

-- La carga inicial (1) ya se ejecutó por partes: se marca como completada
UPDATE control.carga SET fin = SYSDATETIME(), estado = 'OK', mensaje = 'Carga inicial ejecutada por etapas' WHERE id_carga = 1;
GO