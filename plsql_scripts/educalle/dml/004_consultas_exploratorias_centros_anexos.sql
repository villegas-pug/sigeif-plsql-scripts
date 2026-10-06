-- =============================================================
-- Archivo   : dml/004_consultas_exploratorias_centros_anexos.sql
-- Propósito : SELECT exploratorios de espacios de intervención (centros) y anexos (1.3 / 1.4). Solo lectura.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1.3 Espaciones Intervencion

-- * 1.3.1
-- `SP_LISTAR_CENTROS`
SELECT

   -- E.ID_ESP_INTERV AS IDUNIDADORGANICA, -- ! Antes
   E.ID_UNIDADORGANICA_PADRE AS IDUNIDADORGANICA, -- ! Despues
   TO_CHAR(E.ESP_NOMBRE) AS UORNOMBRE,
   NULL AS TIPO_CENTRO,
   DEP.UBILOCALIDAD AS DEPARTAMENTO,
   PROV.UBILOCALIDAD AS PROVINCIA,
   DIST.UBILOCALIDAD AS DISTRITO,
   (
      CASE
         WHEN (E.ID_PERSONAL IS NULL) THEN TO_CHAR(E.ESP_NOMBRE_RESPONSABLE) -- ? Columna Aux
         ELSE (
               PER.PERNOMBRE || ' ' || PER.PERAPEPATERNO || ' ' || PER.PERAPEMATERNO
         )
      END
   ) AS DIRECTOR,
   E.ID_PERSONAL AS IDPERSONAL

FROM SSI_ESP_INTERVENCION E
LEFT JOIN TGUBIGEO DEP ON DEP.UBIDEPARTAMENTO = SUBSTR(E.ESP_UBIGEO, 1, 2)
                        AND DEP.UBIPROVINCIA = '00'
                        AND DEP.UBIDISTRITO = '00'
LEFT JOIN TGUBIGEO PROV ON PROV.UBIDEPARTAMENTO = SUBSTR(E.ESP_UBIGEO, 1, 2)
                        AND PROV.UBIPROVINCIA = SUBSTR(E.ESP_UBIGEO, 3, 2)
                        AND PROV.UBIDISTRITO = '00'
LEFT JOIN TGUBIGEO DIST ON DIST.UBIDEPARTAMENTO = SUBSTR(E.ESP_UBIGEO,1 , 2)
                        AND DIST.UBIPROVINCIA = SUBSTR(E.ESP_UBIGEO,3 , 2)
                        AND DIST.UBIDISTRITO = SUBSTR(E.ESP_UBIGEO,5 , 2)
LEFT JOIN TRPERSONAL TP ON E.ID_PERSONAL = TP.IDPERSONAL
LEFT JOIN TGPERSONA PER ON TP.PRHPERSONA = PER.IDPERSONA
WHERE
      E.ESP_ELIMINADO = 0
      AND E.ESP_ESTADO = 1
      AND E.ID_SERVICIO = 5
ORDER BY E.ESP_NOMBRE;
/

SELECT
   a.*
FROM SSI_ANEXO a
WHERE 
   a.IDUNIDADORGANICA = P_ID_UNIDAD_ORGANICA
   AND a.ANX_ID_SERVICIO  = P_ID_SERVICIO
/
