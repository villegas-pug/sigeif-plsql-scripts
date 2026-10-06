-- =============================================================
-- Archivo   : ddl/002_anexo_alter.sql
-- Propósito : ALTER SSI_ANEXO: agrega ID_SERVICIO_PADRE.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 2.1.3 Servicio padre `EDUCALLE`
ALTER TABLE SSI_ANEXO
   ADD ID_SERVICIO_PADRE NUMBER NULL
/

-- ! COMMIT;
