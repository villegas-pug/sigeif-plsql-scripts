-- =============================================================
-- Tipo     : PROCEDURE
-- Nombre   : PRC_PUNCHE_PATFAM_LISTAR
-- Proposito: Reporte de patrones familiares (SSI_DET_PATFAM) de PUNCHE (servicio 2).
-- Grano    : UNA FILA POR DETALLE ACTIVO de SSI_DET_PATFAM.
-- Parametros (firma en el mismo orden y estilo que 009):
--   p_fecha_ini IN DATE DEFAULT NULL: PA_FECHA_REGISTRA >= inicio; NULL abierto.
--   p_fecha_fin IN DATE DEFAULT NULL: PA_FECHA_REGISTRA < fin + 1; NULL abierto.
--   p_id_zona IN NUMBER DEFAULT -1: NULL o -1 = todas; otro valor = ZO_ID_ZONA exacto.
--   p_cursor_out OUT SYS_REFCURSOR: 17 columnas, alias NRO a FEC_ULT_EJECUCION.
-- Autor    : [ REEMPLAZAR: nombre del autor ]
-- Fecha    : 2026-11-10
-- Alcance  : Solo lectura; SELECT estatico, sin efectos transaccionales.
-- =============================================================
-- CONTRATO Y DECISIONES
-- * Fuente de filas: SSI_DET_PATFAM (dp), unido a SSI_PATFAM (pa), a
--   SSI_POTENCIALES_FAMILIAS (pf) y a SSI_ZONA_INTERVENCION (zi).
-- * Flags estrictos: DP/PA/PF/ZO_ESTADO = 1 y DP/PA/PF/ZO_ELIMINADO = 0.
--   NULL en cualquiera de esos flags EXCLUYE la fila.
-- * Servicio: pf.SI_ID_SERVICIO = 2 (v_id_servicio), fijo, sin parametro.
-- * Fechas: ambos extremos NULL abiertos; se conserva >= inicio y
--   < fin + 1 SIN TRUNC. Se conservan horas: enviar medianoche para dias
--   completos. PA_FECHA_REGISTRA es nullable: un NULL solo entra cuando
--   ambos extremos son NULL. Inicio >= fin + 1 no admite filas.
-- * Zona: NULL o -1 = todas; otro valor filtra zi.ZO_ID_ZONA exacto.
--   Zona desconocida devuelve cursor vacio; no se valida con EXISTS.
-- * Codigo familiar (COD_FAM): codigos_ordenados (servicio 2, tipo 1,
--   CF_ESTADO = 1, CF_ELIMINADO = 0), ROW_NUMBER por PF_ID_FAMILIA con
--   CF_FECHA_REGISTRA DESC NULLS LAST y CF_ID_CODIGO DESC. LEFT JOIN con
--   RN = 1 conserva familias sin codigo como NULL sin multiplicar filas.
--   No se usa MAX(CF_CODIGO) (maximo textual) ni PF_COD_FAMILIA.
-- * Avance (SESIONES_EJECUTADAS, FEC_ULT_EJECUCION): avance_detalle agrega
--   SSI_EJECUCION_SESIONES por DP_ID_DET_PATFAM con ES_REALIZO_SESION = 1,
--   ES_ESTADO = 1 y ES_ELIMINADO = 0. LEFT JOIN; NVL a 0 si no hay
--   ejecuciones. FEC_ULT_EJECUCION es MAX(ES_FEC_HORA_INI) tal cual
--   (TIMESTAMP(6)), sin conversion a texto.
-- * FEC_REG_PATFAM: VARCHAR2(10) DD/MM/YYYY desde PA_FECHA_REGISTRA, con
--   guarda >= DATE '0001-01-01' y NLS fijo; NULL si no hay fecha.
-- * Descripciones de OBJETIVO, MODULO, UNIDAD, TEMA, SESION y TALLER: se
--   leen de *_DESCRIPCION de los maestros unidos desde dp; LEFT JOIN porque
--   sus IDs son nullable. Sin fallback a *_NOMBRE; las descripciones son
--   nullable y pueden salir NULL.
-- * SESION usa dp.SE_ID_SESION, no es.SE_ID_SESION (decision de 001).
-- * CUIDADOR: cuidadores_familia agrega por PF_ID_FAMILIA los integrantes con
--   FI_CUIDADOR = 1, FI_ESTADO = 1 y FI_ELIMINADO = 0, ordenados por
--   FI_ID_INTEGRANTE y unidos con ' / '. 0 cuidadores => NULL; N => todos.
--   No se elige uno por menor ID ni se infiere principalidad. Ya no se usa
--   PA_NOMBRE_CUIDADOR. Nombre: FI_PRIMER_APE, FI_SEGUNDO_APE, FI_NOMBRES
--   normalizados con TRIM y REGEXP_REPLACE(' {2,}', ' ').
-- * TALLERES_EJECUTADOS: talleres_familia cuenta programaciones vigentes de
--   la familia (PD_ESTADO = 1, PD_ELIMINADO = 0, PT_ESTADO = 1,
--   PT_ELIMINADO = 0) para el TA_ID_TALLER del detalle. NO es asistencia:
--   PD_ASISTIO no se filtra. NVL a 0 si no hay programaciones.
-- =============================================================
-- COLUMNAS Y ORIGEN CONFIRMADO EN CATALOGO
-- * NRO: derivado (ROW_NUMBER), orden zona, familia, patfam, detalle.
-- * COD_FAM: SSI_CODIGOS_FAMILIAS.CF_CODIGO (VARCHAR2 50, NOT NULL).
-- * ZONA_INTERV: SSI_ZONA_INTERVENCION.ZO_DESCRIPCION (VARCHAR2 350).
-- * CUIDADOR: LISTAGG sobre SSI_FAMILIA_INTEGRANTES (FI_PRIMER_APE,
--   FI_SEGUNDO_APE, FI_NOMBRES: VARCHAR2 250 c/u, nullable; FI_CUIDADOR
--   NUMBER(1) nullable; FI_ESTADO y FI_ELIMINADO nullable con default 1/0).
-- * MOTIVO_REF: SSI_PATFAM.PA_MOTIVO_REFERENCIA (VARCHAR2 500).
-- * DIAGNOSTICO: SSI_PATFAM.PA_DIAGNOSTICO (VARCHAR2 500).
-- * FEC_REG_PATFAM: SSI_PATFAM.PA_FECHA_REGISTRA (DATE, nullable).
-- * OBJETIVO: SSI_OBJETIVOS_ESPECIFICOS.OE_DESCRIPCION (VARCHAR2 500, nullable).
-- * MODULO: SSI_MODULOS.MO_DESCRIPCION (VARCHAR2 500, nullable).
-- * UNIDAD: SSI_UNIDADES.UN_DESCRIPCION (VARCHAR2 500, nullable).
-- * TEMA: SSI_TEMAS.TE_DESCRIPCION (VARCHAR2 500, nullable).
-- * SESION: SSI_UNIDAD_SESIONES.SE_DESCRIPCION (VARCHAR2 500, nullable).
-- * TALLER: SSI_TALLERES.TA_DESCRIPCION (VARCHAR2 500, nullable).
-- * DESC_DETALLE: SSI_DET_PATFAM.DP_DESCRIPCION (VARCHAR2 200).
-- * SESIONES_EJECUTADAS: COUNT de SSI_EJECUCION_SESIONES.ES_ID_EJECUCION
--   (NOT NULL) con NVL a 0.
-- * TALLERES_EJECUTADOS: COUNT(*) de talleres_familia (SSI_PROG_TALLER_FAMILIAS
--   con PT_ID_PROG_TALLER de SSI_PROG_TALLERES) con NVL a 0; PD_ESTADO,
--   PD_ELIMINADO, PT_ESTADO y PT_ELIMINADO son NUMBER nullable con default.
-- * FEC_ULT_EJECUCION: SSI_EJECUCION_SESIONES.ES_FEC_HORA_INI (TIMESTAMP(6)).
-- =============================================================
-- INFERENCIAS DE JOIN Y CARDINALIDAD (NO FK CONFIRMADAS)
-- * dp.PA_ID_PATFAM = pa.PA_ID_PATFAM: 95%, mismo nombre y tipo NUMBER;
--   dp.PA_ID_PATFAM NOT NULL; N:1 esperado; INNER.
-- * pa.PF_ID_FAMILIA = pf.PF_ID_FAMILIA: 95%, mismo nombre y tipo; N:1;
--   INNER (pa.PF_ID_FAMILIA NOT NULL).
-- * pf.ZO_ID_ZONA = zi.ZO_ID_ZONA: 95%, precedentes 001/003; N:1; INNER
--   excluye familias con zona NULL.
-- * pf.PF_ID_FAMILIA = cf.PF_ID_FAMILIA (codigos_ordenados, RN = 1): 95%,
--   precedente 009; N:0..1 tras la reduccion por ROW_NUMBER.
-- * dp.OE_ID_OBJETIVO, dp.MO_ID_MODULO, dp.UN_ID_UNIDAD, dp.SE_ID_SESION:
--   90%, precedente 001 (lecturas directas desde dp).
-- * dp.TE_ID_TEMA y dp.TA_ID_TALLER: 85%, mismo nombre y tipo, pero el
--   precedente de 002 usa ta.TE_ID_TEMA y ta.TA_ID_TALLER, no dp; N:0..1.
-- * dp.DP_ID_DET_PATFAM = av.DP_ID_DET_PATFAM: 95%, precedente 001
--   (agregado por es.DP_ID_DET_PATFAM); N:0..1 tras el GROUP BY.
-- * fi.PF_ID_FAMILIA = pf.PF_ID_FAMILIA (cuidadores_familia, LEFT JOIN): 95%,
--   mismo nombre y tipo NUMBER; fi.PF_ID_FAMILIA NOT NULL; tras el GROUP BY
--   por PF_ID_FAMILIA, N:0..1.
-- * ptf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA y pt.TA_ID_TALLER = dp.TA_ID_TALLER
--   (talleres_familia, LEFT JOIN): ~85-90%, NO FK confirmada; el vinculo
--   familia+taller es el aprobado para 015. Tras GROUP BY, N:0..1.
-- * ptf.PT_ID_PROG_TALLER = pt.PT_ID_PROG_TALLER (dentro de talleres_familia):
--   95%, mismo nombre, NOT NULL en ambos lados; sin PK/UNIQUE confirmada; si
--   pt se duplica, COUNT(*) sobrecuenta y no se oculta con DISTINCT.
-- * Una fila por detalle presupone unicidad de IDs de PA, PF, ZO, CF,
--   OE, MO, UN, TE, SE, TA y DP. El catalogo no confirma PK/UNIQUE: si
--   algun maestro duplicado multiplica filas, no se oculta con DISTINCT,
--   MAX ni primera fila.
-- * Orden y NRO comparten ZO_ID_ZONA, PF_ID_FAMILIA, PA_ID_PATFAM y
--   DP_ID_DET_PATFAM.
-- =============================================================
-- SUPUESTOS Y RIESGOS
-- * Nombre PRC_PUNCHE_PATFAM_LISTAR: 24 bytes. No requiere Oracle 12.2+
--   por longitud de identificador (el limite de 30 bytes ya no aplica).
--   DBMS_SQL.RETURN_RESULT de las invocaciones comentadas requiere 12c+.
-- * Posibles full scans en SSI_EJECUCION_SESIONES (agregado total antes
--   del JOIN), en SSI_FAMILIA_INTEGRANTES (cuidadores_familia agrega todos
--   los integrantes con FI_CUIDADOR = 1 antes del JOIN) y en
--   SSI_PROG_TALLER_FAMILIAS (doble agregacion: ptf-pt y luego por familia y
--   taller) y en filtros OR-NULL de fecha y zona.
-- * Ordenamiento del conjunto final y de codigos_ordenados para latest.
-- * Varios cuidadores activos por familia (diagnostico D2 de 001): se
--   concatenan con ' / ' sin priorizar uno.
-- * LISTAGG > 4000 bytes => ORA-01489 (error no capturado por el agregado).
--   Cota estatica: cada nombre puede ocupar hasta 752 caracteres (3 x 250
--   mas 2 espacios) y el separador ' / ' suma 3 bytes; con nombres de
--   longitud maxima ~5 cuidadores ya superan 4000 bytes en UTF-8. No se usa
--   ON OVERFLOW TRUNCATE para no ocultar datos. Sin verificar contra datos.
-- * Descripciones (*_DESCRIPCION) nullable: sin fallback a *_NOMBRE pueden
--   salir NULL en registros sin descripcion.
-- * Indices sobre las tablas nuevas no verificados; el catalogo no los
--   documenta.
-- * Cursor vacio no lanza NO_DATA_FOUND. El consumidor es responsable
--   del FETCH y del cierre; errores diferidos al FETCH ocurren alli.
-- * Diagnostico del OPEN <= 2048 BYTES; se conserva la pila original.
-- * Revision exclusivamente estatica: no compilado ni probado en Oracle.
-- =============================================================

CREATE OR REPLACE PROCEDURE PRC_PUNCHE_PATFAM_LISTAR (
   p_fecha_ini  IN DATE DEFAULT NULL,
   p_fecha_fin  IN DATE DEFAULT NULL,
   p_id_zona    IN NUMBER DEFAULT -1,
   p_cursor_out OUT SYS_REFCURSOR
)
IS
   v_id_servicio   SSI_POTENCIALES_FAMILIAS.SI_ID_SERVICIO%TYPE := 2;
   v_tipo_codigo   SSI_CODIGOS_FAMILIAS.CF_TIPO_CODIGO%TYPE := 1;
   v_error_code    NUMBER;
   v_error_message VARCHAR2(4000);
   v_diagnostico   VARCHAR2(4000);
BEGIN
   OPEN p_cursor_out FOR
      WITH codigos_ordenados AS (
         SELECT
            cf.PF_ID_FAMILIA,
            cf.CF_CODIGO,
            ROW_NUMBER() OVER (
               PARTITION BY cf.PF_ID_FAMILIA
               ORDER BY cf.CF_FECHA_REGISTRA DESC NULLS LAST,
                  cf.CF_ID_CODIGO DESC
            ) AS RN
         FROM SSI_CODIGOS_FAMILIAS cf
         WHERE cf.SI_ID_SERVICIO = v_id_servicio
            AND cf.CF_TIPO_CODIGO = v_tipo_codigo
            AND cf.CF_ESTADO = 1
            AND cf.CF_ELIMINADO = 0
      ),
      avance_detalle AS (
         SELECT
            es.DP_ID_DET_PATFAM,
            COUNT(es.ES_ID_EJECUCION) AS total_sesiones,
            MAX(es.ES_FEC_HORA_INI)   AS ultima_ejecucion
         FROM SSI_EJECUCION_SESIONES es
         WHERE es.ES_REALIZO_SESION = 1
            AND es.ES_ESTADO = 1
            AND es.ES_ELIMINADO = 0
         GROUP BY es.DP_ID_DET_PATFAM
      ),
      cuidadores_familia AS (
         SELECT
            fi.PF_ID_FAMILIA,
            LISTAGG(
               REGEXP_REPLACE(
                  TRIM(fi.FI_PRIMER_APE || ' ' || fi.FI_SEGUNDO_APE || ' ' || fi.FI_NOMBRES),
                  ' {2,}',
                  ' '
               ),
               ' / '
            ) WITHIN GROUP (ORDER BY fi.FI_ID_INTEGRANTE) AS NOMBRE_CUIDADOR
         FROM SSI_FAMILIA_INTEGRANTES fi
         WHERE fi.FI_CUIDADOR = 1
            AND fi.FI_ESTADO = 1
            AND fi.FI_ELIMINADO = 0
         GROUP BY fi.PF_ID_FAMILIA
      ),
      talleres_familia AS (
         SELECT
            ptf.PF_ID_FAMILIA,
            pt.TA_ID_TALLER,
            COUNT(*) AS total_talleres
         FROM SSI_PROG_TALLER_FAMILIAS ptf
         JOIN SSI_PROG_TALLERES pt
            ON pt.PT_ID_PROG_TALLER = ptf.PT_ID_PROG_TALLER
         WHERE ptf.PD_ESTADO = 1
            AND ptf.PD_ELIMINADO = 0
            AND pt.PT_ESTADO = 1
            AND pt.PT_ELIMINADO = 0
         GROUP BY ptf.PF_ID_FAMILIA, pt.TA_ID_TALLER
      )
      SELECT
         ROW_NUMBER() OVER (
            ORDER BY zi.ZO_ID_ZONA, pf.PF_ID_FAMILIA, pa.PA_ID_PATFAM,
               dp.DP_ID_DET_PATFAM
         )                                          AS NRO,
         cf.CF_CODIGO                               AS COD_FAM,
         zi.ZO_DESCRIPCION                          AS ZONA_INTERV,
         cu.NOMBRE_CUIDADOR                         AS CUIDADOR,
         pa.PA_MOTIVO_REFERENCIA                    AS MOTIVO_REF,
         pa.PA_DIAGNOSTICO                          AS DIAGNOSTICO,
         CAST(CASE WHEN pa.PA_FECHA_REGISTRA >= DATE '0001-01-01' THEN
            TO_CHAR(EXTRACT(DAY FROM pa.PA_FECHA_REGISTRA), 'FM00', 'NLS_NUMERIC_CHARACTERS=''.,''') || '/'
            || TO_CHAR(EXTRACT(MONTH FROM pa.PA_FECHA_REGISTRA), 'FM00', 'NLS_NUMERIC_CHARACTERS=''.,''') || '/'
            || TO_CHAR(EXTRACT(YEAR FROM pa.PA_FECHA_REGISTRA), 'FM0000', 'NLS_NUMERIC_CHARACTERS=''.,''')
            ELSE NULL END AS VARCHAR2(10))          AS FEC_REG_PATFAM,
         oe.OE_DESCRIPCION                          AS OBJETIVO,
         mo.MO_DESCRIPCION                          AS MODULO,
         un.UN_DESCRIPCION                          AS UNIDAD,
         te.TE_DESCRIPCION                          AS TEMA,
         us.SE_DESCRIPCION                          AS SESION,
         ta.TA_DESCRIPCION                          AS TALLER,
         dp.DP_DESCRIPCION                          AS DESC_DETALLE,
         NVL(av.total_sesiones, 0)                  AS SESIONES_EJECUTADAS,
         NVL(tf.total_talleres, 0)                  AS TALLERES_EJECUTADOS,
         av.ultima_ejecucion                        AS FEC_ULT_EJECUCION
      FROM SSI_DET_PATFAM dp
      JOIN SSI_PATFAM pa
         ON pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
      JOIN SSI_POTENCIALES_FAMILIAS pf
         ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
      JOIN SSI_ZONA_INTERVENCION zi
         ON zi.ZO_ID_ZONA = pf.ZO_ID_ZONA
      LEFT JOIN codigos_ordenados cf
         ON cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND cf.RN = 1
      LEFT JOIN cuidadores_familia cu
         ON cu.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
      LEFT JOIN SSI_OBJETIVOS_ESPECIFICOS oe
         ON oe.OE_ID_OBJETIVO = dp.OE_ID_OBJETIVO
      LEFT JOIN SSI_MODULOS mo
         ON mo.MO_ID_MODULO = dp.MO_ID_MODULO
      LEFT JOIN SSI_UNIDADES un
         ON un.UN_ID_UNIDAD = dp.UN_ID_UNIDAD
      LEFT JOIN SSI_TEMAS te
         ON te.TE_ID_TEMA = dp.TE_ID_TEMA
      LEFT JOIN SSI_UNIDAD_SESIONES us
         ON us.SE_ID_SESION = dp.SE_ID_SESION
      LEFT JOIN SSI_TALLERES ta
         ON ta.TA_ID_TALLER = dp.TA_ID_TALLER
      LEFT JOIN talleres_familia tf
         ON tf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND tf.TA_ID_TALLER = dp.TA_ID_TALLER
      LEFT JOIN avance_detalle av
         ON av.DP_ID_DET_PATFAM = dp.DP_ID_DET_PATFAM
      WHERE dp.DP_ESTADO = 1
         AND dp.DP_ELIMINADO = 0
         AND pa.PA_ESTADO = 1
         AND pa.PA_ELIMINADO = 0
         AND pf.PF_ESTADO = 1
         AND pf.PF_ELIMINADO = 0
         AND zi.ZO_ESTADO = 1
         AND zi.ZO_ELIMINADO = 0
         AND pf.SI_ID_SERVICIO = v_id_servicio
         AND (p_fecha_ini IS NULL OR pa.PA_FECHA_REGISTRA >= p_fecha_ini)
         AND (p_fecha_fin IS NULL OR pa.PA_FECHA_REGISTRA < p_fecha_fin + 1)
         AND (p_id_zona IS NULL OR p_id_zona = -1 OR zi.ZO_ID_ZONA = p_id_zona)
      ORDER BY zi.ZO_ID_ZONA, pf.PF_ID_FAMILIA, pa.PA_ID_PATFAM, dp.DP_ID_DET_PATFAM;
EXCEPTION
   WHEN OTHERS THEN
      v_error_code := SQLCODE;
      v_error_message := SQLERRM;
      v_diagnostico := 'Error en PRC_PUNCHE_PATFAM_LISTAR ['
         || TO_CHAR(v_error_code, 'FM9999999990') || ']: ' || v_error_message;
      -- Recortar por caracteres completos hasta satisfacer el limite BYTES.
      WHILE LENGTHB(v_diagnostico) > 2048 LOOP
         v_diagnostico := SUBSTR(v_diagnostico, 1, LENGTH(v_diagnostico) - 1);
      END LOOP;
      RAISE_APPLICATION_ERROR(-20999, v_diagnostico, TRUE);
END PRC_PUNCHE_PATFAM_LISTAR;
/


-- ! COMMIT;

-- =============================================================
-- INVOCACIONES MANUALES SEPARADAS - COMENTADAS, NO EJECUTADAS
-- Requieren Oracle 12c+ y cliente compatible con resultados implicitos
-- de DBMS_SQL.RETURN_RESULT.
-- Descomentar SOLO un bloque al invocar manualmente en un flujo autorizado.
-- El consumidor maneja errores durante FETCH y cierre del resultado.
-- No hay IDs de zona ficticios: usar -1/NULL o un ID conocido por el caller.
-- =============================================================

-- Caso 1: sin filtros; defaults conservados, notacion nombrada.
-- DECLARE
--    v_cursor SYS_REFCURSOR;
--    v_error_code NUMBER;
--    v_error_message VARCHAR2(4000);
-- BEGIN
--    PRC_PUNCHE_PATFAM_LISTAR(
--       p_cursor_out => v_cursor
--    );
--    DBMS_SQL.RETURN_RESULT(v_cursor);
-- EXCEPTION
--    WHEN OTHERS THEN
--       v_error_code := SQLCODE;
--       v_error_message := SQLERRM;
--       IF v_cursor%ISOPEN THEN
--          CLOSE v_cursor;
--       END IF;
--       RAISE;
-- END;
-- /

-- Caso 2: fechas de ejemplo a medianoche; todas las zonas (-1).
-- DECLARE
--    v_cursor SYS_REFCURSOR;
--    v_error_code NUMBER;
--    v_error_message VARCHAR2(4000);
-- BEGIN
--    PRC_PUNCHE_PATFAM_LISTAR(
--       p_fecha_ini => DATE '2026-09-01',
--       p_fecha_fin => DATE '2026-09-30',
--       p_id_zona => -1,
--       p_cursor_out => v_cursor
--    );
--    DBMS_SQL.RETURN_RESULT(v_cursor);
-- EXCEPTION
--    WHEN OTHERS THEN
--       v_error_code := SQLCODE;
--       v_error_message := SQLERRM;
--       IF v_cursor%ISOPEN THEN
--          CLOSE v_cursor;
--       END IF;
--       RAISE;
-- END;
-- /

-- Caso 3: extremo inicial abierto; zona NULL equivale a todas.
-- DECLARE
--    v_cursor SYS_REFCURSOR;
--    v_error_code NUMBER;
--    v_error_message VARCHAR2(4000);
-- BEGIN
--    PRC_PUNCHE_PATFAM_LISTAR(
--       p_fecha_ini => NULL,
--       p_fecha_fin => DATE '2026-09-30',
--       p_id_zona => NULL,
--       p_cursor_out => v_cursor
--    );
--    DBMS_SQL.RETURN_RESULT(v_cursor);
-- EXCEPTION
--    WHEN OTHERS THEN
--       v_error_code := SQLCODE;
--       v_error_message := SQLERRM;
--       IF v_cursor%ISOPEN THEN
--          CLOSE v_cursor;
--       END IF;
--       RAISE;
-- END;
-- /
