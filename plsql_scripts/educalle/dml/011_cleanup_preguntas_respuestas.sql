-- =============================================================
-- Archivo   : dml/011_cleanup_preguntas_respuestas.sql
-- Propósito : DML DESTRUCTIVO: DELETE de preguntas/respuestas EDUCALLE, UPDATE de respuesta y SELECT asociados.
-- Los COMMIT permanecen comentados. Revisar antes de ejecutar.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- ! Test:
SELECT * FROM SSI_ANEXOS_CABECERA c
WHERE
   c.ID_ANEXO_CABECERA = 419
/

-- ! Eliminar preguntas

-- ! 1
DELETE FROM SSI_ANEXOS_PREGUNTAS p
WHERE
   p.SI_ID_SERVICIO = 5 -- 4275
/

-- ! COMMIT;

SELECT 
   -- p.* 
   COUNT(1)
FROM SSI_ANEXOS_PREGUNTAS p
WHERE
   p.SI_ID_SERVICIO = 5 -- 4275
ORDER BY
   p.AP_ID_PREGUNTA DESC
/

SELECT 
   p.* 
FROM SSI_ANEXOS_PREGUNTAS p
ORDER BY
   p.AP_ID_PREGUNTA DESC
/


SELECT * FROM SSI_UBIGEO_NOMBRES u
WHERE
   u.U_ID_UBIGEO = '040000'
/

SELECT * FROM SSI_ANEXOS_CABECERA ac
ORDER BY
   ac.ID_ANEXO_CABECERA DESC
/

-- ! 2 Eliminar respuestas, si `idPregunta` cambia.
-- 2.1
DELETE FROM SSI_ANEXOS_RESPUESTAS_V2 r
WHERE
   r.AP_ID_PREGUNTA IN (
      SELECT p.AP_ID_PREGUNTA FROM SSI_ANEXOS_PREGUNTAS p
      WHERE
         p.SI_ID_SERVICIO = 5 -- SISEC
   )
/

SELECT 
   r.* 
FROM SSI_ANEXOS_RESPUESTAS_V2 r
WHERE
   r.AP_ID_PREGUNTA IN (
      SELECT p.AP_ID_PREGUNTA FROM SSI_ANEXOS_PREGUNTAS p
      WHERE
         p.SI_ID_SERVICIO = 5 -- SISEC
         -- AND p.AP_ID_PREGUNTA = 4275 -- 4275 → Fecha nacimiento
         AND p.AP_ID_PREGUNTA = 4264 -- 4264 → Fecha ingreso
   )
/

UPDATE SSI_ANEXOS_RESPUESTAS_V2 r
   SET r.AR_RESPUESTA = '2020-12-26'
WHERE
   r.AR_ID_RESPUESTA = 17605 -- 4275 → Fecha nacimiento
/

-- 2.2
-- DELETE FROM SSI_ANEXOS_CABECERA c
SELECT * FROM SSI_ANEXOS_CABECERA c
/* WHERE
   c.ID_ANEXO = 43 */
ORDER BY
   c.ID_ANEXO_CABECERA DESC
/

SELECT * FROM SSI_ANEXO
/

-- ! COMMIT;

SELECT 
   -- p.* 
   COUNT(1)
FROM SSI_ANEXOS_PREGUNTAS p
WHERE
   p.SI_ID_SERVICIO = 5
   -- p.AP_ID_PREGUNTA = 4317
   -- p.AP_ID_PREGUNTA = 4265
/

SELECT 
   MAX(p.AP_ID_PREGUNTA)
FROM SSI_ANEXOS_PREGUNTAS p
/

SELECT * FROM SSI_ANEXOS_RESPUESTAS_V2 r
WHERE
   r.AP_ID_PREGUNTA = 4275
/

-- ! COMMIT;


-- EN PROCESO DE MATRÍCULA