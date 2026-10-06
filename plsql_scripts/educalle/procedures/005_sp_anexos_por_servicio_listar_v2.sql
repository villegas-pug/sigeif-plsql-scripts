-- =============================================================
-- Archivo   : procedures/005_sp_anexos_por_servicio_listar_v2.sql
-- Propósito : SP SP_LISTAR_ANEXOS_POR_SERVICIO_V2 (lista anexos por unidad, servicio y servicio padre).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1.4 Anexos

CREATE OR REPLACE PROCEDURE SP_LISTAR_ANEXOS_POR_SERVICIO_V2 (
    P_ID_UNIDAD_ORGANICA IN NUMBER,
    P_ID_SERVICIO        IN NUMBER,
    P_ID_SERVICIO_PADRE IN NUMBER, -- ! Servicios: `SIGES` | `EDUCALLE`
    P_CURSOR             OUT SYS_REFCURSOR
) AS
BEGIN
    -- Abrimos el cursor para devolver los anexos según unidad y servicio
    OPEN P_CURSOR FOR
      SELECT
         a.*
      FROM SSI_ANEXO a
      WHERE 
         a.IDUNIDADORGANICA = P_ID_UNIDAD_ORGANICA
         AND a.ANX_ID_SERVICIO = P_ID_SERVICIO
         AND a.ID_SERVICIO_PADRE = P_ID_SERVICIO_PADRE;
END;
/

-- ! COMMIT;
