-- =============================================================
-- Archivo   : dml/016_zonas_intervencion_anexos_respuestas_select.sql
-- Propósito : SELECT de solo lectura que lista zonas de intervención, cabeceras de anexos y
--             sus respuestas del servicio 5 (formato largo: una fila por respuesta, con el
--             texto de la pregunta).
-- Origen    : JOINs de procedures/007_sp_anexos_cabecera_listar_v2.sql (USP_LISTAR_ANEXOS_CABECERA_V2).
-- =============================================================

-- * Servicio 5 (constante): se fija en dos puntos que deben cambiarse juntos:
-- *    anx.ID_SERVICIO_PADRE = 5  y  pre.SI_ID_SERVICIO = 5
-- * No se filtra esp.ESP_ELIMINADO (consistente con el SP).
-- * JOIN con respuestas: solo aparecen cabeceras con al menos una respuesta vigente.
-- ! Performance: posible full table scan sobre SSI_ANEXOS_RESPUESTAS_V2 (volumen alto).
SELECT
   /* ZONA DE INTERVENCIÓN */
   esp.ID_ESP_INTERV,
   esp.ESP_NOMBRE,
   esp.SEDE,
   esp.ESP_UBIGEO,
   CASE
      WHEN ubi.U_ID_UBIGEO IS NULL THEN NULL
      ELSE ubi.U_DEPARTAMENTO || ' / ' || ubi.U_PROVINCIA || ' / ' || ubi.U_DISTRITO
   END AS ESP_INTERV_UBICACION,
   /* CABECERA */
   ac.ID_ANEXO_CABECERA,
   ac.ID_ANEXO,
   ac.ID_CENTRO,
   ac.CORRELATIVO,
   NVL(ac.CENTRO, uor.UORNOMBRE) AS NOMBRE_CENTRO,
   ac.PERIODO,
   ac.CODIGO_NNA,
   /* ANEXO */
   anx.ANX_CODIGO2,
   anx.ANX_NOMBRE,
   /* RESPUESTA */
   pre.AP_ID_PREGUNTA,
   pre.AP_NUM_GRUPO,
   pre.AP_NUM_PREGUNTA,
   pre.AP_PREGUNTA,
   res.AR_ID_RESPUESTA,
   res.AR_RESPUESTA
FROM SSI_ANEXOS_CABECERA ac
JOIN SSI_ANEXO anx
   ON anx.ID_ANEXO = ac.ID_ANEXO
/* ----- Centro: TGUNIDADORGANICA ----- */
LEFT JOIN TGUNIDADORGANICA uor
   ON uor.IDUNIDADORGANICA = ac.ID_CENTRO
/* ----- Espacio de intervención: SEDE y ubicación (Dep / Prov / Dist) ----- */
LEFT JOIN SSI_ESP_INTERVENCION esp
   ON esp.ID_ESP_INTERV = ac.ID_ESP_INTERV
LEFT JOIN SSI_UBIGEO_NOMBRES ubi
   ON ubi.U_ID_UBIGEO = esp.ESP_UBIGEO
/* ----- Respuestas de la cabecera: ID_ANEXO + ID_CENTRO + CORRELATIVO ----- */
JOIN SSI_ANEXOS_RESPUESTAS_V2 res
   ON res.ID_ANEXO = ac.ID_ANEXO
  AND res.ID_CENTRO = ac.ID_CENTRO
  AND res.CORRELATIVO = ac.CORRELATIVO
  AND res.AR_ELIMINADO = 0
/* ----- Texto de la pregunta (servicio 5) ----- */
JOIN SSI_ANEXOS_PREGUNTAS pre
   ON pre.AP_ID_PREGUNTA = res.AP_ID_PREGUNTA
  AND pre.SI_ID_SERVICIO = 5
  AND pre.AP_ELIMINADO = 0
WHERE
   ac.ELIMINADO = 0
   AND anx.ID_SERVICIO_PADRE = 5
   AND ROWNUM <= 10
ORDER BY
   ac.ID_ANEXO_CABECERA DESC,
   pre.AP_NUM_GRUPO,
   pre.AP_NUM_PREGUNTA
/
