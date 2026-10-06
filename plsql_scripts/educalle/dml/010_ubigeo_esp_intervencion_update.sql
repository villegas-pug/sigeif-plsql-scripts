-- =============================================================
-- Archivo   : dml/010_ubigeo_esp_intervencion_update.sql
-- Propósito : Normaliza ESP_UBIGEO a 6 dígitos en SSI_ESP_INTERVENCION (LPAD) y SELECT de apoyo.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

SELECT * FROM SSI_ESP_INTERVENCION i
WHERE
   i.ESP_UBIGEO = '040000'
ORDER BY
   i.ID_ESP_INTERV DESC
/

-- ? Actualizar 6 digitos de `UBIGEO`
UPDATE SSI_ESP_INTERVENCION i
SET
   i.ESP_UBIGEO = (
                     CASE
                        WHEN i.ESP_UBIGEO IS NOT NULL THEN LPAD(i.ESP_UBIGEO, 6, '0')
                        ELSE i.ESP_UBIGEO
                     END
   )
/

-- ! COMMIT;
