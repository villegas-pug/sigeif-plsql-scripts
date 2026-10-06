-- =============================================================
-- Archivo   : dml/006_anexo_servicio_padre_update.sql
-- Propósito : Workflow cabecera de anexos: UPDATE SSI_ANEXO.ID_SERVICIO_PADRE = 4 y SELECT de apoyo.
-- Requiere: ddl/002_anexo_alter.sql
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- ? 2. Cabecera de Anexos
SELECT
   a.*
FROM SSI_ANEXO a
ORDER BY
   a.ID_ANEXO DESC
/

UPDATE SSI_ANEXO a
   SET a.ID_SERVICIO_PADRE = 4
WHERE
   a.ID_SERVICIO_PADRE IS NULL
/

SELECT * FROM SSI_ANEXOS_CABECERA ac
ORDER  BY
   ac.ID_ANEXO_CABECERA DESC
/

-- ? 3. Preguntas
-- SEC0501-2026-0025
SELECT 
   pe.*
FROM TRPERSONAL p
JOIN TGPERSONA pe ON p.PRHPERSONA =  pe.IDPERSONA
WHERE
   p.IDPERSONAL = 21132
/

SELECT * FROM TGPERSONA pe
/
--
