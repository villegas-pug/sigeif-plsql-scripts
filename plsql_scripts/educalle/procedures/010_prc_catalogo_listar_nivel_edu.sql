-- =============================================================
-- Archivo   : procedures/010_prc_catalogo_listar_nivel_edu.sql
-- Propósito : SP PRC_SISEC_CATALOGO_LISTAR_NIVEL_EDU (catálogo tipo/nivel/grado educativo) y su bloque de prueba.
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- EBR – Educación Básica Regular 
-- EBA – Educación Básica Alternativa 
-- EBE – Educación Básica Especial
-- SUPERIOR – Educación Superior (No Universitaria / Universitaria)

-- NOTA: los IDs 9000-9030 de SUPERIOR son PROVISIONALES (sin colisión con los
-- rangos 1277-1304, 3018-3036 y 5580-5596). Deben validarse contra TGCATALOGO
-- (IDCATALOGO) antes de pasar a producción y reemplazarse por los IDs reales.


CREATE OR REPLACE PROCEDURE PRC_SISEC_CATALOGO_LISTAR_NIVEL_EDU
(
   p_id_tipo_edu   IN  NUMBER,
   p_id_nivel_edu  IN  NUMBER,
   p_cursor        OUT SYS_REFCURSOR
)
AS
   v_sql_base   CLOB;
   v_sql_filtro CLOB;
   v_sql_final  CLOB;
BEGIN
   IF p_id_tipo_edu IS NULL AND p_id_nivel_edu IS NULL THEN

      v_sql_base := q'[
         SELECT
            t1.id_t1 AS idcatalogo,
            t1.nombre AS catdescripcion
         FROM (
            SELECT 3018 AS id_t1, 'EBR - EDUCACIÓN BÁSICA REGULAR' AS nombre FROM DUAL
            UNION ALL SELECT 3019, 'EBA - EDUCACIÓN BÁSICA ALTERNATIVA' FROM DUAL
            -- UNION ALL SELECT 1277, 'EDA' FROM DUAL
            UNION ALL SELECT 5580, 'EBE - EDUCACIÓN BÁSICA ESPECIAL' FROM DUAL
            -- IDs 9000-9030 (SUPERIOR) provisionales: validar contra TGCATALOGO
            UNION ALL SELECT 9000, 'SUPERIOR' FROM DUAL
         ) t1
         ORDER BY t1.id_t1
      ]';

      OPEN p_cursor FOR v_sql_base;

   ELSIF p_id_tipo_edu IS NOT NULL THEN

      v_sql_base := q'[
         SELECT
            t2.id_t2 AS idcatalogo,
            t2.nombre AS catdescripcion
         FROM (
            SELECT 3018 AS id_t1, 3021 AS id_t2, 'INICIAL' AS nombre FROM DUAL
            UNION ALL SELECT 3018, 3022, 'PRIMARIA' FROM DUAL
            UNION ALL SELECT 3018, 3023, 'SECUNDARIA' FROM DUAL
            UNION ALL SELECT 3019, 1278, 'INICIAL' FROM DUAL
            UNION ALL SELECT 3019, 1279, 'INTERMEDIO' FROM DUAL
            UNION ALL SELECT 3019, 1280, 'AVANZADO' FROM DUAL
            UNION ALL SELECT 1277, 1281, 'INICIAL' FROM DUAL
            UNION ALL SELECT 1277, 1282, 'INTERMEDIO' FROM DUAL
            UNION ALL SELECT 1277, 1283, 'AVANZADO' FROM DUAL
            UNION ALL SELECT 5580, 5581, 'INICIAL' FROM DUAL
            UNION ALL SELECT 5580, 5582, 'PRIMARIA' FROM DUAL
            UNION ALL SELECT 5580, 5583, 'SECUNDARIA' FROM DUAL
            -- IDs 9000-9030 (SUPERIOR) provisionales: validar contra TGCATALOGO
            UNION ALL SELECT 9000, 9001, 'SUPERIOR NO UNIVERSITARIA' FROM DUAL
            UNION ALL SELECT 9000, 9002, 'SUPERIOR UNIVERSITARIA' FROM DUAL
         ) t2
      ]';

      v_sql_filtro := ' WHERE t2.id_t1 = :p_id_tipo_edu ORDER BY t2.id_t2';
      v_sql_final := v_sql_base || v_sql_filtro;

      OPEN p_cursor FOR v_sql_final USING p_id_tipo_edu;

   ELSIF p_id_nivel_edu IS NOT NULL THEN

      v_sql_base := q'[
         SELECT
            t3.id_t3 AS idcatalogo,
            t3.nombre AS catdescripcion
         FROM (
            SELECT 3021 AS id_t2, 1284 AS id_t3, '0-2 AÑOS' AS nombre FROM DUAL
            UNION ALL SELECT 3021, 1285, '3-5 AÑOS' FROM DUAL
            UNION ALL SELECT 3022, 3026, '1RO PRIM' FROM DUAL
            UNION ALL SELECT 3022, 3027, '2DO PRIM' FROM DUAL
            UNION ALL SELECT 3022, 3028, '3RO PRIM' FROM DUAL
            UNION ALL SELECT 3022, 3029, '4TO PRIM' FROM DUAL
            UNION ALL SELECT 3022, 3030, '5TO PRIM' FROM DUAL
            UNION ALL SELECT 3022, 3031, '6TO PRIM' FROM DUAL
            UNION ALL SELECT 3023, 3032, '1RO SEC' FROM DUAL
            UNION ALL SELECT 3023, 3033, '2DO SEC' FROM DUAL
            UNION ALL SELECT 3023, 3034, '3RO SEC' FROM DUAL
            UNION ALL SELECT 3023, 3035, '4TO SEC' FROM DUAL
            UNION ALL SELECT 3023, 3036, '5TO SEC' FROM DUAL
            UNION ALL SELECT 1278, 1286, '1RO INIC' FROM DUAL
            UNION ALL SELECT 1278, 1287, '2DO INIC' FROM DUAL
            UNION ALL SELECT 1279, 1288, '1RO INTER' FROM DUAL
            UNION ALL SELECT 1279, 1289, '2DO INTER' FROM DUAL
            UNION ALL SELECT 1279, 1290, '3RO INTER' FROM DUAL
            UNION ALL SELECT 1280, 1291, '1RO AVANZ' FROM DUAL
            UNION ALL SELECT 1280, 1292, '2DO AVANZ' FROM DUAL
            UNION ALL SELECT 1280, 1293, '3RO AVANZ' FROM DUAL
            UNION ALL SELECT 1280, 1294, '4TO AVANZ' FROM DUAL
            UNION ALL SELECT 1281, 1295, '1RO INIC' FROM DUAL
            UNION ALL SELECT 1281, 1296, '2DO INIC' FROM DUAL
            UNION ALL SELECT 1282, 1297, '3RO INTER' FROM DUAL
            UNION ALL SELECT 1282, 1298, '4TO INTER' FROM DUAL
            UNION ALL SELECT 1282, 1299, '5TO INTER' FROM DUAL
            UNION ALL SELECT 1283, 1300, '1RO AVANZ' FROM DUAL
            UNION ALL SELECT 1283, 1301, '2DO AVANZ' FROM DUAL
            UNION ALL SELECT 1283, 1302, '3RO AVANZ' FROM DUAL
            UNION ALL SELECT 1283, 1303, '4TO AVANZ' FROM DUAL
            UNION ALL SELECT 1283, 1304, '5TO AVANZ' FROM DUAL
            UNION ALL SELECT 5581, 5584, '1RO INIC' FROM DUAL
            UNION ALL SELECT 5581, 5585, '2DO INIC' FROM DUAL
            UNION ALL SELECT 5582, 5586, '1RO PRIM' FROM DUAL
            UNION ALL SELECT 5582, 5587, '2DO PRIM' FROM DUAL
            UNION ALL SELECT 5582, 5588, '3RO PRIM' FROM DUAL
            UNION ALL SELECT 5582, 5589, '4TO PRIM' FROM DUAL
            UNION ALL SELECT 5582, 5590, '5TO PRIM' FROM DUAL
            UNION ALL SELECT 5582, 5591, '6TO PRIM' FROM DUAL
            UNION ALL SELECT 5583, 5592, '1RO SEC' FROM DUAL
            UNION ALL SELECT 5583, 5593, '2DO SEC' FROM DUAL
            UNION ALL SELECT 5583, 5594, '3RO SEC' FROM DUAL
            UNION ALL SELECT 5583, 5595, '4TO SEC' FROM DUAL
            UNION ALL SELECT 5583, 5596, '5TO SEC' FROM DUAL
            -- IDs 9000-9030 (SUPERIOR) provisionales: validar contra TGCATALOGO
            UNION ALL SELECT 9001, 9010, 'CICLO I' FROM DUAL
            UNION ALL SELECT 9001, 9011, 'CICLO II' FROM DUAL
            UNION ALL SELECT 9001, 9012, 'CICLO III' FROM DUAL
            UNION ALL SELECT 9001, 9013, 'CICLO IV' FROM DUAL
            UNION ALL SELECT 9001, 9014, 'CICLO V' FROM DUAL
            UNION ALL SELECT 9001, 9015, 'CICLO VI' FROM DUAL
            UNION ALL SELECT 9001, 9016, 'NO APLICA/NO SABE' FROM DUAL
            UNION ALL SELECT 9002, 9020, 'CICLO I' FROM DUAL
            UNION ALL SELECT 9002, 9021, 'CICLO II' FROM DUAL
            UNION ALL SELECT 9002, 9022, 'CICLO III' FROM DUAL
            UNION ALL SELECT 9002, 9023, 'CICLO IV' FROM DUAL
            UNION ALL SELECT 9002, 9024, 'CICLO V' FROM DUAL
            UNION ALL SELECT 9002, 9025, 'CICLO VI' FROM DUAL
            UNION ALL SELECT 9002, 9026, 'CICLO VII' FROM DUAL
            UNION ALL SELECT 9002, 9027, 'CICLO VIII' FROM DUAL
            UNION ALL SELECT 9002, 9028, 'CICLO IX' FROM DUAL
            UNION ALL SELECT 9002, 9029, 'CICLO X' FROM DUAL
            UNION ALL SELECT 9002, 9030, 'NO APLICA/NO SABE' FROM DUAL
         ) t3
      ]';

      v_sql_filtro := ' WHERE t3.id_t2 = :p_id_nivel_edu ORDER BY t3.id_t3';
      v_sql_final := v_sql_base || v_sql_filtro;

      OPEN p_cursor FOR v_sql_final USING p_id_nivel_edu;

   ELSE
      OPEN p_cursor FOR
         SELECT
            NULL AS idcatalogo,
            NULL AS catdescripcion
         FROM DUAL
         WHERE 1 = 0;
   END IF;

EXCEPTION
   WHEN OTHERS THEN
      IF p_cursor%ISOPEN THEN
         CLOSE p_cursor;
      END IF;

      DBMS_OUTPUT.PUT_LINE('Error en PRC_SISEC_CATALOGO_LISTAR_NIVEL_EDU');
      DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
      RAISE;
END PRC_SISEC_CATALOGO_LISTAR_NIVEL_EDU;
/

-- ! COMMIT;

DECLARE
   c_resultado_busqueda SYS_REFCURSOR;
BEGIN
   PRC_SISEC_CATALOGO_LISTAR_NIVEL_EDU(9000, NULL, c_resultado_busqueda);
   DBMS_SQL.RETURN_RESULT(c_resultado_busqueda);
END;
/
