-- =============================================================
-- Archivo   : dml/005_consultas_test_cabecera_respuestas.sql
-- Propósito : SELECT de prueba de respuestas y workflow 1.6 (centros). Solo lectura; DELETE comentado.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- ! Test
SELECT * FROM SSI_ANEXOS_RESPUESTAS_V2 r
WHERE
   -- r.AP_ID_PREGUNTA = 4275
   -- r.AP_ID_PREGUNTA = 4259
   r.AP_ID_PREGUNTA = 4273
ORDER BY
   r.AR_ID_RESPUESTA DESC
/

-- USP_LISTAR_ANEXOS_CABECERA_V2

-- * 1.6 **Work Flow**

-- ? 1. Centros
SELECT * FROM SSI_ESP_INTERVENCION i
ORDER BY
   i.ID_ESP_INTERV DESC
/

/*
DELETE FROM SSI_ESP_INTERVENCION i
WHERE
   i.ID_ESP_INTERV BETWEEN 52 AND 223
/

*/

-- ! COMMIT;
