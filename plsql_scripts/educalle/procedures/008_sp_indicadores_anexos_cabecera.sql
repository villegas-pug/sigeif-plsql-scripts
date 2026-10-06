-- =============================================================
-- Archivo   : procedures/008_sp_indicadores_anexos_cabecera.sql
-- Propósito : SP USP_INDICADORES_ANEXOS_CABECERA (indicadores EDUCALLE) y su bloque de prueba.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 1.6 Indicadores EDUCALLE

-- * 1.6.1 SP Indicadores
CREATE OR REPLACE PROCEDURE USP_INDICADORES_ANEXOS_CABECERA
(
   p_id_servicio_padre IN NUMBER,
   p_meta_mensual      IN NUMBER DEFAULT 400,
   p_cursor            OUT SYS_REFCURSOR
)
AS
   /*
   * Propósito : Calcula indicadores operativos desde SSI_ANEXOS_CABECERA.
   *
   * Indicadores:
   *   - EDUCADORES_ACTIVOS   : cantidad distinta de ID_RESP_SUPERVISION.
   *   - INTERVENCIONES_HOY   : fichas registradas hoy (FECHA_REGISTRA).
   *   - REGISTROS_ESTE_MES   : fichas registradas en el mes en curso.
   *   - META_MENSUAL_PORCENTAJE : avance (registros_este_mes / meta) * 100.
   *
   * Parámetros:
   *   p_id_servicio_padre (IN  NUMBER) -> ID_SERVICIO_PADRE del anexo.
   *   p_meta_mensual      (IN  NUMBER) -> Meta mensual de registros.
   *   p_cursor            (OUT SYS_REFCURSOR) -> Cursor con una única fila.
   *
   * Autor     : rguevarav
   * Fecha     : 2026-06-20
   */
BEGIN
   OPEN p_cursor FOR
      SELECT
         COUNT(DISTINCT AC.ID_RESP_SUPERVISION) AS "educadoresActivos",
         COUNT(DISTINCT CASE
                           WHEN TRUNC(AC.FECHA_REGISTRA) = TRUNC(SYSDATE)
                           THEN AC.ID_ANEXO_CABECERA
                        END) AS "intervencionesHoy",
         COUNT(DISTINCT CASE
                           WHEN TRUNC(AC.FECHA_REGISTRA, 'MM') = TRUNC(SYSDATE, 'MM')
                           THEN AC.ID_ANEXO_CABECERA
                        END) AS "registrosEsteMes",
         p_meta_mensual AS "metaMensualValor",
         ROUND(
            (COUNT(DISTINCT CASE
                               WHEN TRUNC(AC.FECHA_REGISTRA, 'MM') = TRUNC(SYSDATE, 'MM')
                               THEN AC.ID_ANEXO_CABECERA
                            END) / NULLIF(p_meta_mensual, 0)) * 100,
            2
         ) AS "metaMensualPorcentaje",
         SYSDATE AS "fechaConsulta"
      FROM SSI_ANEXOS_CABECERA AC
      JOIN SSI_ANEXO A ON A.ID_ANEXO = AC.ID_ANEXO
      WHERE
         AC.ELIMINADO = 0
         AND NVL(A.ANX_ELIMINADO, 0) = 0
         AND A.ID_SERVICIO_PADRE = p_id_servicio_padre;

EXCEPTION
   WHEN OTHERS THEN
      IF p_cursor%ISOPEN THEN
         CLOSE p_cursor;
      END IF;
      DBMS_OUTPUT.PUT_LINE('Error en USP_INDICADORES_ANEXOS_CABECERA');
      DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
      RAISE;
END USP_INDICADORES_ANEXOS_CABECERA;
/

-- * 1.6.2 Test SP Indicadores
DECLARE
   c_resultado SYS_REFCURSOR;
BEGIN
   USP_INDICADORES_ANEXOS_CABECERA(5, 400, c_resultado);
   DBMS_SQL.RETURN_RESULT(c_resultado);
END;
/

-- ! COMMIT;
