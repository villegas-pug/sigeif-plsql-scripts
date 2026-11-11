-- =============================================================
-- Archivo   : dml/017_zonas_intervencion_anexos_pivot_select.sql
-- =============================================================

-- * Contiene DOS sentencias, cada una terminada en "/":
-- *    1) Validación label↔ID: confirmar que cada AP_ID_PREGUNTA corresponde al texto del mapeo.
-- *    2) Pivote: una fila por cabecera de anexo, una columna por pregunta.
-- * Sin binds: no hay entrada de usuario; todos los literales son fijos.
-- * Servicio 5 (constante): anx.ID_SERVICIO_PADRE = 5 y pre.SI_ID_SERVICIO = 5.
-- * Deduplicación: RN = 1 por (ID_ANEXO, ID_CENTRO, CORRELATIVO, AP_ID_PREGUNTA), conservando
-- *    la respuesta con mayor AR_ID_RESPUESTA. Preguntas de selección múltiple pierden valores.
-- * Pregunta 4273 (dni|nombres|pri_ape|seg_ape): parseo por posición fija, sin REGEXP_SUBSTR que salte vacíos.
-- ! Performance: posible full table scan sobre SSI_ANEXOS_RESPUESTAS_V2 (volumen alto).
-- ! El catálogo no documenta unicidad de (ID_ANEXO, ID_CENTRO, CORRELATIVO) en SSI_ANEXOS_CABECERA.

-- ----- 1) Validación label↔ID (ejecutar antes del pivote) -----
SELECT
   pre.AP_ID_PREGUNTA,
   pre.AP_PREGUNTA,
   pre.AP_TIPO_CONTROL
FROM SSI_ANEXOS_PREGUNTAS pre
WHERE pre.SI_ID_SERVICIO = 5
  AND pre.AP_ELIMINADO = 0
  AND pre.AP_ID_PREGUNTA IN (4276, 4269, 4270, 4271, 4272, 4331, 4273, 4274, 4275, 4327, 4277)
ORDER BY
   pre.AP_NUM_GRUPO,
   pre.AP_NUM_PREGUNTA
/

-- ----- 2) Pivote: una fila por cabecera de anexo -----
WITH rsp AS (
   /* Respuesta vigente más reciente por cabecera y pregunta */
   SELECT
      res.ID_ANEXO,
      res.ID_CENTRO,
      res.CORRELATIVO,
      res.AP_ID_PREGUNTA,
      res.AR_RESPUESTA,
      ROW_NUMBER() OVER (
         PARTITION BY res.ID_ANEXO, res.ID_CENTRO, res.CORRELATIVO, res.AP_ID_PREGUNTA
         ORDER BY res.AR_ID_RESPUESTA DESC
      ) AS RN
   FROM SSI_ANEXOS_RESPUESTAS_V2 res
   JOIN SSI_ANEXOS_PREGUNTAS pre
      ON pre.AP_ID_PREGUNTA = res.AP_ID_PREGUNTA
     AND pre.SI_ID_SERVICIO = 5
     AND pre.AP_ELIMINADO = 0
   WHERE res.AR_ELIMINADO = 0
     AND res.AP_ID_PREGUNTA IN (4276, 4269, 4270, 4271, 4272, 4331, 4273, 4274, 4275, 4327, 4277)
),
piv AS (
   SELECT
      rsp.ID_ANEXO,
      rsp.ID_CENTRO,
      rsp.CORRELATIVO,
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4276 THEN rsp.AR_RESPUESTA END) AS PAIS_NACIMIENTO,        -- 4276 País de nacimiento
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4269 THEN rsp.AR_RESPUESTA END) AS TIENE_DNI,              -- 4269 ¿Cuenta con Documento Nacional de Identidad - DNI?
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4270 THEN rsp.AR_RESPUESTA END) AS MOTIVO_SIN_DNI,         -- 4270 ¿Cuál es el motivo por el que no cuenta con DNI?
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4271 THEN rsp.AR_RESPUESTA END) AS ESPECIFICAR_MOTIVO,     -- 4271 Especificar
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4272 THEN rsp.AR_RESPUESTA END) AS TIPO_DOC_4272,          -- 4272 ¿Cuál es el tipo de documento con el que cuenta?
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4331 THEN rsp.AR_RESPUESTA END) AS TIPO_DOC_4331,          -- 4331 ¿Cuál es el tipo de documento con el que cuenta?
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4273 THEN rsp.AR_RESPUESTA END) AS RESP_4273,              -- 4273 Nro. de documento (valor compuesto), cruda para parsear
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4274 THEN rsp.AR_RESPUESTA END) AS GENERO,                 -- 4274 Género
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4275 THEN rsp.AR_RESPUESTA END) AS FECHA_NACIMIENTO,       -- 4275 Fecha de nacimiento
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4327 THEN rsp.AR_RESPUESTA END) AS EDAD,                   -- 4327 Edad
      MAX(CASE WHEN rsp.AP_ID_PREGUNTA = 4277 THEN rsp.AR_RESPUESTA END) AS UBIGEO_NACIMIENTO       -- 4277 Ubigeo nacimiento
   FROM rsp
   WHERE rsp.RN = 1
   GROUP BY
      rsp.ID_ANEXO,
      rsp.ID_CENTRO,
      rsp.CORRELATIVO
)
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
   /* PREGUNTAS PIVOTADAS */
   piv.PAIS_NACIMIENTO,
   piv.TIENE_DNI,
   piv.MOTIVO_SIN_DNI,
   piv.ESPECIFICAR_MOTIVO,
   piv.TIPO_DOC_4272,
   piv.TIPO_DOC_4331,
   /* 4273 parseada por posición: dni|nombres|pri_ape|seg_ape (campos vacíos se conservan) */
   REGEXP_SUBSTR(piv.RESP_4273, '([^|]*)([|]|$)', 1, 1, NULL, 1) AS NRO_DOCUMENTO,      -- campo 1: dni
   REGEXP_SUBSTR(piv.RESP_4273, '([^|]*)([|]|$)', 1, 2, NULL, 1) AS APELLIDO_PATERNO,            -- campo 2: nombres
   REGEXP_SUBSTR(piv.RESP_4273, '([^|]*)([|]|$)', 1, 3, NULL, 1) AS APELLIDO_MATERNO,   -- campo 3: primer apellido
   REGEXP_SUBSTR(piv.RESP_4273, '([^|]*)([|]|$)', 1, 4, NULL, 1) AS NOMBRES,   -- campo 4: segundo apellido
   piv.GENERO,
   piv.FECHA_NACIMIENTO,
   piv.EDAD,
   piv.UBIGEO_NACIMIENTO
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
/* ----- Respuestas pivotadas: ID_ANEXO + ID_CENTRO + CORRELATIVO ----- */
JOIN piv
   ON piv.ID_ANEXO = ac.ID_ANEXO
  AND piv.ID_CENTRO = ac.ID_CENTRO
  AND piv.CORRELATIVO = ac.CORRELATIVO
WHERE
   ac.ELIMINADO = 0
   AND anx.ID_SERVICIO_PADRE = 5
   AND ROWNUM <= 10  -- límite de filas para evitar full scan de tabla grande
ORDER BY
   ac.ID_ANEXO_CABECERA DESC
/
