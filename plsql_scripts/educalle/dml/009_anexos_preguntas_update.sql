-- =============================================================
-- Archivo   : dml/009_anexos_preguntas_update.sql
-- Propósito : UPDATE de AP_MODO_CONTROL y AP_VISTA_CONTROL en SSI_ANEXOS_PREGUNTAS (SI_ID_SERVICIO = 4).
-- Requiere: ddl/003_anexos_preguntas_alter.sql (ejecutar después).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

UPDATE SSI_ANEXOS_PREGUNTAS p
   SET p.AP_MODO_CONTROL = 'editable'
WHERE
   p.SI_ID_SERVICIO = 4
/
UPDATE SSI_ANEXOS_PREGUNTAS p
   SET p.AP_VISTA_CONTROL = 'default'
WHERE
   p.SI_ID_SERVICIO = 4
/
