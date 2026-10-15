-- =============================================================
-- Archivo   : ddl/004_anexos_cabecera_alter.sql
-- Propósito : ALTER SSI_ANEXOS_CABECERA: agrega FECHA_INSCRIPCION.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 2.3 Getion de `FechaInscripcion` && `CodigoNNA`

-- * 2.3.1
ALTER TABLE SSI_ANEXOS_CABECERA
   ADD FECHA_INSCRIPCION DATE NULL
/

-- * 2.3.2
ALTER TABLE SSI_ANEXOS_CABECERA
   ADD ID_ESP_INTERV NUMBER NULL
/

-- ! COMMIT;