-- =============================================================
-- Archivo   : dml/007_zona_intervencion_insert.sql
-- Propósito : INSERT de la zona de intervención 'SEDE CENTRAL' (EDUCALLE).
-- Requiere: ddl/001_esp_intervencion_alter.sql
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 2.1.2 Inserta `Zona Intervencion`
INSERT INTO SSI_ESP_INTERVENCION (ID_ESP_INTERV, ID_SERVICIO, ESP_NOMBRE, ESP_UBIGEO, ESP_NOMBRE_RESPONSABLE, ID_UNIDADORGANICA_PADRE, ID_SERVICIO_PADRE, ESP_ESTADO, ESP_ELIMINADO) 
VALUES (51, 1, 'SEDE CENTRAL', 150121, 'SEDE CENTRAL', 1146, 5, 1, 0);

SELECT * FROM SSI_ESP_INTERVENCION i
ORDER BY
   i.ID_ESP_INTERV DESC
/

-- ! COMMIT;
