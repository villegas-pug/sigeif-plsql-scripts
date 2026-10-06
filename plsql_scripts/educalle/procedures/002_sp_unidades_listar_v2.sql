-- =============================================================
-- Archivo   : procedures/002_sp_unidades_listar_v2.sql
-- Propósito : SP USP_LISTAR_UNIDADES_V2 (lista unidades por servicio padre).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1.1.1 Actualizar `SP`
CREATE OR REPLACE PROCEDURE USP_LISTAR_UNIDADES_V2 (
    p_id_servicio_padre IN NUMBER,
    c_resultado OUT SYS_REFCURSOR
)
AS
BEGIN
    OPEN C_RESULTADO FOR
        SELECT DISTINCT
            a.IDUNIDADORGANICA AS idUnidad,
            a.ANX_UNIDAD_ORGANICA AS nombreUnidad
        FROM SSI_ANEXO a
        WHERE 
            NVL(a.ANX_ELIMINADO, 0) = 0
            AND a.ID_SERVICIO_PADRE = p_id_servicio_padre
        ORDER BY a.ANX_UNIDAD_ORGANICA;
END;
/
