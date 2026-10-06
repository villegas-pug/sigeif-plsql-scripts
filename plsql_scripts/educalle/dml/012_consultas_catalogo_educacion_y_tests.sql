-- =============================================================
-- Archivo   : dml/012_consultas_catalogo_educacion_y_tests.sql
-- Propósito : SELECT de catálogo de educación, tests finales y UPDATE de ANX_REQ_OBLIGATORIEDAD del anexo 43.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

SELECT * FROM TGCATALOGO c
WHERE
   c.IDCATALOGO IN (
      3021,
      3022,
      3023,
      1278,
      1279,
      1280,
      1281,
      1282,
      1283,
      5581,
      5582,
      5583
   )
/

-- * 1. TIPOS EDUCACION
SELECT * FROM TGCATALOGO c
WHERE
   c.CATGRUPO = 38
   AND c.CATSUBGRUPO = 38
   AND c.catestado = 1
/

-- * 2. NIVEL EDUCATIVO
SELECT * FROM TGCATALOGO c
WHERE
   c.CATGRUPO = 38
   AND c.CATSUBGRUPO = 39
   AND c.catestado = 1
/

-- ! Test
SELECT * FROM SSI_ANEXOS_PREGUNTAS p
WHERE
   p.SI_ID_SERVICIO = 5
ORDER BY
   p.AP_ID_PREGUNTA DESC
/

SELECT * FROM SSI_ANEXOS_RESPUESTAS_V2 r
ORDER BY
   r.AR_ID_RESPUESTA DESC
/

SELECT 
   p.AP_TIPO_CONTROL
FROM SSI_ANEXOS_PREGUNTAS p
WHERE
   p.SI_ID_SERVICIO = 5
GROUP BY
   p.AP_TIPO_CONTROL
/

SELECT 
   p.*
FROM SSI_ANEXOS_PREGUNTAS p
WHERE
   p.SI_ID_SERVICIO = 4
/

SELECT 
   p.*
FROM SSI_UBIGEO_NOMBRES p
/

SELECT * FROM SSI_ANEXO a
WHERE
   a.ID_ANEXO = 43
/

UPDATE SSI_ANEXO a
   SET
      a.ANX_REQ_OBLIGATORIEDAD = 0
WHERE
   a.ID_ANEXO = 43
/

-- ! COMMIT;

-- ! COMMIT;
