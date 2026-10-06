-- =============================================================
-- Archivo   : dml/003_consultas_exploratorias_unidades_servicios.sql
-- Propósito : SELECT exploratorios de unidades y servicios (análisis EDUCALLE 1.1 / 1.2). Solo lectura.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1. Analisis Exploratorio `EDUCALLE`

-- * 1.1 Unidades

-- `USP_LISTAR_UNIDADES`
SELECT DISTINCT
   IDUNIDADORGANICA AS idUnidad,
   ANX_UNIDAD_ORGANICA AS nombreUnidad
FROM SSI_ANEXO
WHERE 
   NVL(ANX_ELIMINADO, 0) = 0
ORDER BY 
   ANX_UNIDAD_ORGANICA
/

-- * 1.2 Servicios

-- `USP_LISTAR_UNIDADES_SERVICIOS`

SELECT 
   DISTINCT
   ANX_ID_SERVICIO AS idServicio,
   ANX_SERVICIO AS nombreServicio
FROM SSI_ANEXO
WHERE 
   IDUNIDADORGANICA = P_ID_UNIDAD_ORGANICA
   AND NVL(ANX_ELIMINADO, 0) = 0
ORDER BY 
   ANX_SERVICIO
/
