-- =============================================================
-- Archivo   : procedures/011_sp_actualizar_anexo_completo_v2.sql
-- Propósito : SP USP_ACTUALIZAR_ANEXO_COMPLETO_V2 (actualiza cabecera y detalle de respuestas).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- =============================================================
-- Tipo      : PROCEDURE
-- Nombre    : USP_ACTUALIZAR_ANEXO_COMPLETO_V2
-- Proposito : Propuesta para unificar la actualizacion e insercion
--             de detalle en SSI_ANEXOS_RESPUESTAS_V2 usando una sola
--             lectura del JSON y la misma logica de busqueda del
--             bloque "Actualizar detalle".
-- Parametros:
--   p_id_cabecera          IN  NUMBER
--   p_id_anexo             IN  NUMBER
--   p_id_centro            IN  NUMBER
--   p_fecha_aplicacion     IN  DATE
--   p_fecha_registro       IN  DATE
--   p_usu_modifica         IN  NUMBER
--   p_id_resp_supervision  IN  NUMBER
--   p_id_director          IN  NUMBER
--   p_id_supervisado       IN  VARCHAR2
--   p_respuestas_json      IN  CLOB
--   p_periodo              IN  VARCHAR2
--   p_tipo                 IN  VARCHAR2
--   p_acreditacion_vigente IN  NUMBER
--   p_fecha_acreditacion   IN  DATE
--   p_modalidad            IN  VARCHAR2
--   p_correlativo          OUT NUMBER
-- Autor     : OpenCode
-- Fecha     : 2026-07-05
-- =============================================================
CREATE OR REPLACE PROCEDURE USP_ACTUALIZAR_ANEXO_COMPLETO_V2 (
   p_id_cabecera          IN NUMBER,
   p_id_anexo             IN NUMBER,
   p_id_centro            IN NUMBER,
   p_fecha_aplicacion     IN DATE,
   p_fecha_registro       IN DATE,
   p_usu_modifica         IN NUMBER,
   p_id_resp_supervision  IN NUMBER,
   p_id_director          IN NUMBER,
   p_id_supervisado       IN VARCHAR2,
   p_respuestas_json      IN CLOB,
   p_periodo              IN VARCHAR2,
   p_tipo                 IN VARCHAR2,
   p_acreditacion_vigente IN NUMBER,
   p_fecha_acreditacion   IN DATE,
   p_modalidad            IN VARCHAR2,
   p_correlativo          OUT NUMBER
)
AS
   v_correlativo NUMBER;
BEGIN
   SELECT ac.CORRELATIVO
     INTO v_correlativo
     FROM SSI_ANEXOS_CABECERA ac
    WHERE ac.ID_ANEXO_CABECERA = p_id_cabecera;

   UPDATE SSI_ANEXOS_CABECERA ac
      SET ac.FECHA_APLICACION      = p_fecha_aplicacion,
          ac.FECHA_REGISTRO        = p_fecha_registro,
          ac.USU_MODIFICA          = p_usu_modifica,
          ac.FECHA_MODIFICA        = SYSDATE,
          ac.ID_RESP_SUPERVISION   = p_id_resp_supervision,
          ac.ID_DIRECTOR           = p_id_director,
          ac.ID_SUPERVISADO        = p_id_supervisado,
          ac.PERIODO               = p_periodo,
          ac.TIPO                  = p_tipo,
          ac.ACREDITACION_VIGENTE  = p_acreditacion_vigente,
          ac.FECHA_ACREDITACION    = p_fecha_acreditacion,
          ac.MODALIDAD             = p_modalidad
    WHERE ac.ID_ANEXO_CABECERA = p_id_cabecera;

   FOR r IN (
      SELECT jt.ap_id_pregunta,
             jt.ar_respuesta,
             jt.ar_respuesta2,
             jt.ar_observacion,
             jt.ar_puntaje
        FROM JSON_TABLE(
                p_respuestas_json,
                '$[*]'
                COLUMNS (
                   ap_id_pregunta NUMBER PATH '$.idPregunta',
                   ar_respuesta   VARCHAR2(4000) PATH '$.respuesta',
                   ar_respuesta2  VARCHAR2(4000) PATH '$.respuesta2',
                   ar_observacion VARCHAR2(4000) PATH '$.observacion',
                   ar_puntaje     NUMBER PATH '$.puntaje'
                )
             ) jt
   ) LOOP
      UPDATE SSI_ANEXOS_RESPUESTAS_V2 ar
         SET ar.AR_RESPUESTA      = r.ar_respuesta,
             ar.AR_RESPUESTA2     = r.ar_respuesta2,
             ar.AR_OBSERVACION    = r.ar_observacion,
             ar.AR_PUNTAJE        = r.ar_puntaje,
             ar.AR_USU_MODIFICA   = p_usu_modifica,
             ar.AR_FECHA_MODIFICA = SYSDATE
       WHERE ar.ID_ANEXO       = p_id_anexo
         AND ar.ID_CENTRO      = p_id_centro
         AND ar.CORRELATIVO    = v_correlativo
         AND ar.AP_ID_PREGUNTA = r.ap_id_pregunta;

      IF SQL%ROWCOUNT = 0 THEN
         INSERT INTO SSI_ANEXOS_RESPUESTAS_V2 (
            AR_ID_RESPUESTA,
            ID_ANEXO,
            ID_CENTRO,
            CORRELATIVO,
            FECHA_APLICACION,
            AP_ID_PREGUNTA,
            AR_RESPUESTA,
            AR_RESPUESTA2,
            AR_OBSERVACION,
            AR_PUNTAJE,
            AR_USU_REGISTRA,
            AR_FECHA_REGISTRA
         )
         VALUES (
            SEQ_SSI_ANEXOS_RESP_V2.NEXTVAL,
            p_id_anexo,
            p_id_centro,
            v_correlativo,
            p_fecha_aplicacion,
            r.ap_id_pregunta,
            r.ar_respuesta,
            r.ar_respuesta2,
            r.ar_observacion,
            r.ar_puntaje,
            p_usu_modifica,
            SYSDATE
         );
      END IF;
   END LOOP;

   p_correlativo := v_correlativo;
   COMMIT;

EXCEPTION
   WHEN NO_DATA_FOUND THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(
         -20001,
         'No se encontro la cabecera con ID ' || p_id_cabecera
      );
   WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
END USP_ACTUALIZAR_ANEXO_COMPLETO_V2;
/

-- ! COMMIT;
