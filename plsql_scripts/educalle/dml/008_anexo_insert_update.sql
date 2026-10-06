-- =============================================================
-- Archivo   : dml/008_anexo_insert_update.sql
-- Propósito : INSERT del anexo 43 (FICHA INSCRIPCIÓN DEL NNA) y UPDATE de IDUNIDADORGANICA.
-- Requiere: ddl/002_anexo_alter.sql
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 2.1.4 Inserta `Anexo`

INSERT INTO SSI_ANEXO(
   ID_ANEXO, 
   ANX_CODIGO, 
   ANX_NOMBRE, 
   ANX_DESCRIPCION, 
   IDUNIDADORGANICA, 
   ANX_UNIDAD_ORGANICA, 
   ANX_ID_SERVICIO, 
   ANX_SERVICIO, 
   ANX_ESTADO, 
   ANX_ELIMINADO, 
   ANX_FEC_REGISTRA, 
   ANX_USU_REGISTRA, 
   ANX_CODIGO2, 
   ANX_REQ_VALIDACION, 
   ANX_REQ_SUPERVISADOS, 
   ANX_REQ_OBLIGATORIEDAD, 
   ANX_REQ_DIRECTOR,
   ID_SERVICIO_PADRE) 
VALUES(
   43, -- ID_ANEXO
   'ANEXO 01', -- ANX_CODIGO
   'FICHA INSCRIPCIÓN DEL NNA',-- ANX_NOMBRE
   'Ficha de Inscripción del NNA', -- ANX_DESCRIPCION
   90, -- IDUNIDADORGANICA
   'EDUCALLE',-- ANX_UNIDAD_ORGANICA
   1, -- ANX_ID_SERVICIO
   'Servicio de Educadores de Calle', -- ANX_SERVICIO
   1, -- ANX_ESTADO
   0, -- ANX_ELIMINADO
   SYSDATE, -- ANX_FEC_REGISTRA
   1, -- ANX_USU_REGISTRA
   'EDUCALLE', -- ANX_CODIGO2
   1, -- ANX_REQ_VALIDACION
   0, -- ANX_REQ_SUPERVISADOS
   1, -- ANX_REQ_OBLIGATORIEDAD
   0, -- ANX_REQ_DIRECTOR
   5 -- EDUCALLE
);
/

UPDATE SSI_ANEXO a
   SET a.IDUNIDADORGANICA = 1
WHERE
   a.ID_ANEXO = 43
/

-- ! COMMIT;
