-- =============================================================
-- Archivo   : procedures/006_sp_preguntas_buscar_por_parametros_v2.sql
-- Propósito : SP USP_BUSCAR_PREGUNTAS_POR_PARAMETROS2_V2 (busca preguntas de anexo).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1.4 Instrumentos

-- * 1.4.1 Instrumentos
-- * 1.4.2 Actualizar `SP`
create or replace PROCEDURE USP_BUSCAR_PREGUNTAS_POR_PARAMETROS2_V2
(
   p_servicio IN NUMBER,
   p_anexo IN NUMBER,
   p_grupo IN NUMBER DEFAULT NULL,
   p_servicio_padre IN NUMBER DEFAULT NULL, -- ! Servicios: `SIGES` | `EDUCALLE`
   c_resultado OUT SYS_REFCURSOR
)
IS
BEGIN

   OPEN c_resultado FOR
      SELECT

         p.AP_ID_PREGUNTA AS IDPREGUNTA,
         p.SI_ID_SERVICIO2 AS IDSERVICIO,
         p.AP_NUM_ANEXO AS NUMANEXO,
         p.AP_NUM_GRUPO AS NUMGRUPO,
         p.AP_NUM_PREGUNTA AS NUMPREGUNTA,
         p.AP_MODO_CONTROL AS MODOCONTROL,
         p.AP_ICONO_CONTROL AS ICONOCONTROL,
         p.AP_VISTA_CONTROL AS VISTACONTROL,
         p.AP_EDITABLE AS EDITABLE,
         p.AP_URL_SERVICIO AS URLSERVICIO,
         p.AP_REQ_DISPARADOR AS REQDISPARADOR,
         p.AP_HTTP_METODO AS HTTPMETODO,
         p.AP_HTTP_PARAMS AS HTTPPARAMS,
         p.AP_EDITABLE_BIFURCACIONES AS EDITABLEBIFURCACIONES,
         p.AP_LONG AS LNG,
         p.AP_LONG_BIFURCACION AS LNGBIFURCACION,
         p.AP_RANGO_LONGITUD AS RANGOLONGITUD,
         p.AP_REQ_ALFNUM AS REQALFNUM,
         p.AP_REQ_CONTADOR AS REQCONTADOR,
         p.AP_BLOQ_SUBMIT_SI_INVALIDO AS BLOQSUBMITSIINVALIDO,
         p.AP_DEFAULT_VALUE_BIFURCACIONES AS DEFAULTVALUEBIFURCACIONES,
         p.AP_DEFAULT_VALUE AS DEFAULTVALUE,

         -- * Nuevo
         P.AP_COND_RANGO_LONGITUD AS CONDRANGOLONGITUD,

         REPLACE(
            REPLACE(
               REPLACE(
                  REPLACE(
                     REPLACE(p.AP_PREGUNTA, CHR(9), ''),
                  CHR(10), ''),
               ' ', '<>'),
            '><', ''),
         '<>', ' ') AS PREGUNTA,

         (
            CASE
               WHEN a.ANX_REQ_OBLIGATORIEDAD = 1 THEN p.AP_OBLIGATORIA1 -- ? Si obligatorieda de anexo es `1`, mantiene de pregunta
               ELSE 0
            END
         )
         AS OBLIGATORIA,
         (
            CASE
               WHEN a.ANX_REQ_OBLIGATORIEDAD = 1 THEN P.AP_OBLIGATORIA2 -- ? Si obligatorieda de anexo es `1`, mantiene de pregunta
               ELSE 0
            END
         ) AS OBLIGATORIA2,

         p.AP_OBLIGATORIA1 AS REQ_OBLIGATORIA1_CIERRE, -- ? Se valida en cierre de ficha
         P.AP_OBLIGATORIA2 AS REQ_OBLIGATORIA2_CIERRE, -- ? Se valida en cierre de ficha

         p.AP_OPCIONES AS OPCIONES,
         p.AP_TIPO_CONTROL AS TIPOCONTROL,
         P.AP_PREGUNTA2 AS PREGUNTA2,
         P.AP_TIPO_CONTROL2 AS TIPO_CONTROL2,
         P.AP_OPCIONES2 AS OPCIONES2,
         P.AP_TIPO_DATO1 AS TIPODATO1,
         P.AP_TIPO_DATO2 AS TIPODATO2,
         P.AP_CONDICION AS CONDICION

      FROM SSI_ANEXOS_PREGUNTAS p
      JOIN SSI_ANEXO a ON p.AP_NUM_ANEXO = a.ID_ANEXO
                       AND p.SI_ID_SERVICIO = p_servicio_padre
      WHERE
         p.SI_ID_SERVICIO2 = p_servicio
         AND p.AP_NUM_ANEXO = p_anexo
         AND (p.AP_NUM_GRUPO = p_grupo OR p_grupo IS NULL)

      ORDER BY
         p.SI_ID_SERVICIO2,
         p.AP_NUM_ANEXO,
         p.AP_NUM_GRUPO,
         p.AP_NUM_PREGUNTA;

END;
/

-- ! COMMIT;
