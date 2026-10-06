-- =============================================================
-- Archivo   : procedures/003_sp_unidades_servicios_listar_v2.sql
-- Propósito : SP USP_LISTAR_UNIDADES_SERVICIOS_V2 (lista servicios por unidad y servicio padre).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1.2.1 Actualizar `SP`
CREATE OR REPLACE PROCEDURE USP_LISTAR_UNIDADES_SERVICIOS_V2 (
    P_ID_UNIDAD_ORGANICA IN NUMBER,
    P_ID_SERVICIO_PADRE IN NUMBER,
    C_RESULTADO OUT SYS_REFCURSOR
)
AS
BEGIN
   OPEN C_RESULTADO FOR
      SELECT 
         DISTINCT
         a.ANX_ID_SERVICIO AS idServicio,
         a.ANX_SERVICIO AS nombreServicio
      FROM SSI_ANEXO a
      WHERE a.IDUNIDADORGANICA = P_ID_UNIDAD_ORGANICA
      AND NVL(a.ANX_ELIMINADO, 0) = 0
      AND a.ID_SERVICIO_PADRE = P_ID_SERVICIO_PADRE
      ORDER BY ANX_SERVICIO;
END;
/

-- ! COMMIT;
