-- =============================================================
-- Archivo   : ddl/001_esp_intervencion_alter.sql
-- Propósito : ALTER SSI_ESP_INTERVENCION: agrega ID_SERVICIO_PADRE (zonas de intervención EDUCALLE).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 2. **Work Flow DDL** 

-- * 2.1 Registro de `Zonas Intervencion`

-- * 2.1.1 Servicio padre `EDUCALLE`
ALTER TABLE SSI_ESP_INTERVENCION
   ADD ID_SERVICIO_PADRE NUMBER NULL
/

-- * 2.1.2 
ALTER TABLE SSI_ESP_INTERVENCION
   ADD SEDE VARCHAR2(500) NULL
/

-- ! COMMIT;
