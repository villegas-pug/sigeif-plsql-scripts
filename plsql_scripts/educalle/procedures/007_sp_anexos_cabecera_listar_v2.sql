-- =============================================================
-- Archivo   : procedures/007_sp_anexos_cabecera_listar_v2.sql
-- Propósito : SP USP_LISTAR_ANEXOS_CABECERA_V2 (lista cabeceras de anexos con respuestas clave).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1.5

-- * 1.5.1
-- * 1.5.2 Actualizar `SP`
CREATE OR REPLACE PROCEDURE USP_LISTAR_ANEXOS_CABECERA_V2
(
   p_id_servicio_padre IN NUMBER,
   p_cursor OUT SYS_REFCURSOR
)
AS
   /*
   * Propósito : Lista las cabeceras de anexos (SSI_ANEXOS_CABECERA) con datos
   *             del anexo (SSI_ANEXO) y centro (TGUNIDADORGANICA), agregando
   *             respuestas de 5 preguntas específicas desde
   *             SSI_ANEXOS_RESPUESTAS_V2 (NOMBRES parseado, EDAD calculada,
   *             GENERO, FECHA_ABORDAJE y FECHA_INGRESO).
   *
   * Parámetros:
   *   p_id_servicio_padre (IN  NUMBER)        -> ID_SERVICIO_PADRE del anexo.
   *   p_cursor            (OUT SYS_REFCURSOR) -> Cursor con el resultset.
   *
   * Autor     : rguevarav
   * Fecha     : 2026-06-20
   *
   * Relación  : SSI_ANEXOS_CABECERA se une a SSI_ANEXOS_RESPUESTAS_V2 por la
   *             tripa ID_ANEXO + ID_CENTRO + CORRELATIVO. Cada pregunta es una
   *             fila distinta (diferenciada por AP_ID_PREGUNTA), por lo que se
   *             requieren 5 LEFT JOINs independientes.
   *
   *             Adicionalmente, AC.ID_RESP_SUPERVISION se resuelve mediante
   *             TRPERSONAL.IDPERSONAL -> TGPERSONA.IDPERSONA para obtener
   *             el ID y nombre del educador de calle (campos ID_EDUCADOR_CALLE
   *             y NOMBRE_EDUCADOR_CALLE). LEFT JOIN para preservar cabeceras
   *             sin educador asignado.
   *
   *             Adicionalmente, SEDE y ESP_INTERV_UBICACION (Departamento /
   *             Provincia / Distrito) se resuelven mediante
   *             AC.ID_ESP_INTERV -> SSI_ESP_INTERVENCION y
   *             EI.ESP_UBIGEO -> SSI_UBIGEO_NOMBRES (LEFT JOIN). Ambos campos
   *             son NULL si la cabecera no tiene espacio de intervención.
   */
BEGIN
   OPEN p_cursor FOR
      SELECT
         
         /* CABECERA */
        AC.ID_ANEXO_CABECERA,
        AC.ID_ANEXO,
        AC.ID_CENTRO,
        AC.CORRELATIVO,
        AC.USU_REGISTRA,
        AC.ESTADO,
        AC.ELIMINADO,

        /* ANEXO */
        A.ANX_CODIGO2,
        A.ANX_NOMBRE,
        A.ANX_UNIDAD_ORGANICA,
        A.ANX_SERVICIO,          -- ¿ ESTE ES EL SERVICIO

        /* CENTRO */
        NVL(AC.CENTRO, U.UORNOMBRE) AS NOMBRE_CENTRO, -- * Nuevo
        
        /* ...  */
        AC.PERIODO,
        AC.TIPO,
        A.ANX_REQ_VALIDACION,
        A.ANX_REQ_SUPERVISADOS,
        A.ANX_REQ_DIRECTOR,
         
         /* ===== PREGUNTA 4271 - NOMBRES ===== */
         /* Formato: DNI|APELLIDO_PATERNO|APELLIDO_MATERNO|NOMBRES */
         /*NVL(REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 1), NULL) AS NRO_DOCUMENTO,
         NVL(REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 2), NULL) AS APELLIDO_PATERNO,
         NVL(REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 3), NULL) AS APELLIDO_MATERNO,
         NVL(REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 4), NULL) AS NOMBRES,*/
         NVL2(
            REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 2),
            TRIM(
               REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 2) || ' ' ||
               REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 3) || ' ' ||
               REGEXP_SUBSTR(R_NOM.AR_RESPUESTA, '[^|]+', 1, 4)
            ),
            NULL
         ) AS NOMBRECOMPLETO,
         /* ===== PREGUNTA 4273 - EDAD (fecha de nacimiento) ===== */
         /* Formato: YYYY-MM-DD (ISO 8601), ej. 2026-06-19 */
         /* CASE
            WHEN R_EDAD.AR_RESPUESTA IS NOT NULL
            THEN TO_DATE(R_EDAD.AR_RESPUESTA, 'YYYY-MM-DD')
            ELSE NULL
         END AS FECHA_NACIMIENTO, */
         CASE
            WHEN R_EDAD.AR_RESPUESTA IS NOT NULL
            THEN TRUNC(
                    MONTHS_BETWEEN(SYSDATE, TO_DATE(R_EDAD.AR_RESPUESTA, 'YYYY-MM-DD')) / 12
                 )
            ELSE 0
         END AS EDAD,
         /* ===== PREGUNTA 4272 - GENERO ===== */
         R_GEN.AR_RESPUESTA AS GENERO,
         /* ===== PREGUNTA 4263 - FECHA DE ABORDAJE ===== */
         /* Formato: YYYY-MM-DD (ISO 8601) */
         CASE
            WHEN (R_FAB.AR_RESPUESTA IS NOT NULL) THEN TO_DATE(R_FAB.AR_RESPUESTA, 'YYYY-MM-DD')
            ELSE NULL
         END AS FECHAABORDAJE,
         /* ===== PREGUNTA 4264 - FECHA DE INGRESO ===== */
         /* Formato: YYYY-MM-DD (ISO 8601) */
         CASE
            WHEN (R_FING.AR_RESPUESTA IS NOT NULL) THEN TO_DATE(R_FING.AR_RESPUESTA, 'YYYY-MM-DD')
            ELSE AC.FECHA_INSCRIPCION 
         END AS FECHAINGRESO,
         /* ===== Educador de calle (ID_RESP_SUPERVISION) ===== */
         AC.ID_RESP_SUPERVISION AS ID_EDUCADOR_CALLE,
         per_resp.PERNOMBRE || ' ' ||
         per_resp.PERAPEPATERNO || ' ' ||
         per_resp.PERAPEMATERNO AS NOMBRE_EDUCADOR_CALLE,

         /* ===== Código NNA ===== */
         AC.CODIGO_NNA AS CODIGO_NNA,

         /* ===== SEDE ===== */
         EI.SEDE AS SEDE,
         CASE
            WHEN UN.U_ID_UBIGEO IS NULL THEN NULL
            ELSE UN.U_DEPARTAMENTO || ' / ' || UN.U_PROVINCIA || ' / ' || UN.U_DISTRITO
         END AS ESP_INTERV_UBICACION

      FROM SSI_ANEXOS_CABECERA AC
      LEFT JOIN SSI_ANEXO A
         ON A.ID_ANEXO = AC.ID_ANEXO
      LEFT JOIN TGUNIDADORGANICA U
         ON U.IDUNIDADORGANICA = AC.ID_CENTRO
      /* ----- Espacio de intervención: SEDE y ubicación (Dep / Prov / Dist) ----- */
      LEFT JOIN SSI_ESP_INTERVENCION EI
         ON EI.ID_ESP_INTERV = AC.ID_ESP_INTERV
      LEFT JOIN SSI_UBIGEO_NOMBRES UN
         ON UN.U_ID_UBIGEO = EI.ESP_UBIGEO
      /* ----- Pregunta 4273: NOMBRES ----- */
      LEFT JOIN SSI_ANEXOS_RESPUESTAS_V2 R_NOM
         ON R_NOM.ID_ANEXO    = AC.ID_ANEXO
        AND R_NOM.ID_CENTRO   = AC.ID_CENTRO
        AND R_NOM.CORRELATIVO = AC.CORRELATIVO
        AND R_NOM.AP_ID_PREGUNTA = 4273
        AND R_NOM.AR_ELIMINADO   = 0
      /* ----- Pregunta 4275: EDAD (fecha de nacimiento) ----- */
      LEFT JOIN SSI_ANEXOS_RESPUESTAS_V2 R_EDAD
         ON R_EDAD.ID_ANEXO    = AC.ID_ANEXO
        AND R_EDAD.ID_CENTRO   = AC.ID_CENTRO
        AND R_EDAD.CORRELATIVO = AC.CORRELATIVO
        AND R_EDAD.AP_ID_PREGUNTA = 4275
        AND R_EDAD.AR_ELIMINADO   = 0
      /* ----- Pregunta 4274: GENERO ----- */
      LEFT JOIN SSI_ANEXOS_RESPUESTAS_V2 R_GEN
         ON R_GEN.ID_ANEXO    = AC.ID_ANEXO
        AND R_GEN.ID_CENTRO   = AC.ID_CENTRO
        AND R_GEN.CORRELATIVO = AC.CORRELATIVO
        AND R_GEN.AP_ID_PREGUNTA = 4274
        AND R_GEN.AR_ELIMINADO   = 0
      /* ----- Pregunta 4263: FECHA DE ABORDAJE ----- */
      LEFT JOIN SSI_ANEXOS_RESPUESTAS_V2 R_FAB
         ON R_FAB.ID_ANEXO    = AC.ID_ANEXO
        AND R_FAB.ID_CENTRO   = AC.ID_CENTRO
        AND R_FAB.CORRELATIVO = AC.CORRELATIVO
        AND R_FAB.AP_ID_PREGUNTA = 4265
        AND R_FAB.AR_ELIMINADO   = 0
      /* ----- Pregunta 4264: FECHA DE INGRESO ----- */
      LEFT JOIN SSI_ANEXOS_RESPUESTAS_V2 R_FING
         ON R_FING.ID_ANEXO    = AC.ID_ANEXO
        AND R_FING.ID_CENTRO   = AC.ID_CENTRO
        AND R_FING.CORRELATIVO = AC.CORRELATIVO
        AND R_FING.AP_ID_PREGUNTA = 4264
        AND R_FING.AR_ELIMINADO   = 0
      /* ----- Educador de calle: TRPERSONAL/TGPERSONA ----- */
      LEFT JOIN TRPERSONAL tp_resp
         ON tp_resp.IDPERSONAL = ac.ID_RESP_SUPERVISION
      LEFT JOIN TGPERSONA per_resp
         ON per_resp.IDPERSONA = tp_resp.PRHPERSONA
      WHERE
         AC.ELIMINADO = 0
         AND A.ID_SERVICIO_PADRE = p_id_servicio_padre
      ORDER BY
         AC.ID_ANEXO_CABECERA DESC;

EXCEPTION
   WHEN OTHERS THEN
      IF p_cursor%ISOPEN THEN
         CLOSE p_cursor;
      END IF;
      DBMS_OUTPUT.PUT_LINE('Error en USP_LISTAR_ANEXOS_CABECERA_V2');
      DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
      RAISE;
END;
/

-- ! COMMIT;
