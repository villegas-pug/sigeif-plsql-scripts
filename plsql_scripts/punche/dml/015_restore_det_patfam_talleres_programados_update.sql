-- =============================================================================
-- Tipo     : DML (UPDATE) - restauracion logica
-- Nombre   : 015_restore_det_patfam_talleres_programados_update.sql
-- Propósito: Restaurar DP_ELIMINADO de 1 a 0 en SSI_DET_PATFAM cuando el
--            taller del detalle (TA_ID_TALLER) tiene programacion vigente para
--            la misma familia. Servicio PUNCHE (SI_ID_SERVICIO = 2) y zona
--            indicada por bind.
-- Autor    : [ REEMPLAZAR: nombre del autor ]
-- Fecha    : 2026-11-10
-- Fuente   : plsql_scripts/oracle_schema_tables_catalog.md
--            SSI_DET_PATFAM ~17249, SSI_PATFAM ~17568,
--            SSI_POTENCIALES_FAMILIAS ~17587, SSI_PROG_TALLERES ~17712,
--            SSI_PROG_TALLER_FAMILIAS ~17738, SSI_ZONA_INTERVENCION ~17911.
-- Estilo   : 007 y 008 (estructura y header). Columnas explicitas, sin codigos fijos.
-- =============================================================================
-- Alcance:
--   - SET exclusivo de DP_ELIMINADO (1 -> 0). No se modifican DP_ESTADO,
--     DP_USUARIO_ELIMINA, DP_FECHA_ELIMINA, DP_USU_MODIFICA ni
--     DP_FECHA_MODIFICA.
--   - Vinculo INFERIDO (no FK confirmada en el catalogo):
--       SSI_DET_PATFAM.PA_ID_PATFAM            -> SSI_PATFAM.PA_ID_PATFAM
--       SSI_PATFAM.PF_ID_FAMILIA               -> SSI_POTENCIALES_FAMILIAS.PF_ID_FAMILIA
--       SSI_PROG_TALLER_FAMILIAS.PF_ID_FAMILIA -> SSI_POTENCIALES_FAMILIAS.PF_ID_FAMILIA
--       SSI_PROG_TALLER_FAMILIAS.PT_ID_PROG_TALLER -> SSI_PROG_TALLERES.PT_ID_PROG_TALLER
--       SSI_DET_PATFAM.TA_ID_TALLER = SSI_PROG_TALLERES.TA_ID_TALLER
--     No se usa SSI_PROG_TALLER_FAMILIAS.DP_ID_DET_PATFAM (columna nullable).
--   - Programacion solo vigente: NVL(PD_ELIMINADO,0) = 0 y NVL(PT_ELIMINADO,0) = 0.
--   - Predicado con EXISTS anidados. En 1.3 los JOIN solo exponen columnas
--     del padre; sus filtros replican el predicado.
-- Binds (cargar en el cliente; sin sustitucion textual):
--   :p_nombre_zona VARCHAR2 : nombre (parcial) de la zona PUNCHE. Solo en 1.1.
--   :p_id_zona     NUMBER   : ZO_ID_ZONA confirmado en 1.1. Usado en 1.2, 1.3,
--                             Fase 2 y Fase 3.
-- Gates MANUALES (ejecutar por fases; NO ejecutar el archivo completo):
--   1. 1.1 debe devolver exactamente 1 fila. 0 o mas de 1: DETENER.
--   2. Filas de 1.3 = TOTAL_CANDIDATOS de 1.2. Si no coinciden: DETENER
--      (multiplicidad no esperada en SSI_PATFAM o SSI_POTENCIALES_FAMILIAS).
--   3. Guardar la salida COMPLETA de 1.4 (todas las filas) FUERA de este script
--      ANTES de la Fase 2. Esas filas son el rollback (ver Fase 4).
--   4. Revisar PA_ELIMINADO_PADRE y PF_ELIMINADO_PADRE de 1.3 (informativos).
--      Decision aprobada: SE RESTAURAN tambien los detalles con padre eliminado.
--   5. Aprobar TOTAL_CANDIDATOS de 1.2. Si es 0, no ejecutar la Fase 2.
--   6. Filas afectadas de la Fase 2 = TOTAL_CANDIDATOS (1.2) = SUM(IDS_EN_BLOQUE)
--      de 1.4. Fase 3 en la misma sesion. Solo despues decidir COMMIT o ROLLBACK.
-- Advertencias:
--   - PADRES ELIMINADOS: el predicado NO filtra PA_ELIMINADO (SSI_PATFAM) ni
--     PF_ELIMINADO (SSI_POTENCIALES_FAMILIAS). Por decision del usuario, un
--     detalle con padre eliminado SI se restaura. Verificar el conteo en 1.3
--     (columnas PA_ELIMINADO_PADRE y PF_ELIMINADO_PADRE).
--   - Triggers, PK, FK e indices de estas tablas NO estan verificados en el
--     catalogo. Las uniones son las aprobadas, no relaciones confirmadas.
--   - Posibles full table scans sobre SSI_DET_PATFAM: indices no verificados.
--     NVL sobre PD_ELIMINADO y PT_ELIMINADO puede impedir usar un indice.
--   - Evitar concurrencia: los SELECTs previos no bloquean candidatos.
--     Mantener autocommit desactivado.
--   - Hijas no modificadas: SSI_PROG_TALLER_FAMILIAS.DP_ID_DET_PATFAM y
--     SSI_EJECUCION_SESIONES.DP_ID_DET_PATFAM (relaciones no confirmadas).
--   - Cada sentencia termina en "/" sin ";" (convencion de 008) para evitar
--     re-ejecucion desde el buffer de SQL*Plus al combinar ";" y "/".
--     Las sentencias generadas por 1.4 tampoco llevan ";": ejecutar cada una
--     seguida de una linea "/".
-- =============================================================================

-- =============================================================================
-- FASE 1 - IDENTIFICACION Y PREVALIDACION (solo lectura)
-- =============================================================================

-- 1.1 Identificar la zona PUNCHE por nombre parcial y extraer el ID.
--     Esperado: 1 fila. Si devuelve 0 o mas de 1: DETENER.
--     Registrar ZO_ID_ZONA como valor de :p_id_zona.
--     ZO_ESTADO y ZO_ELIMINADO son informativos (no filtran).
SELECT
   zo.ZO_ID_ZONA,
   '[' || zo.ZO_DESCRIPCION || ']' AS DESCRIPCION_DELIMITADA,
   zo.SI_ID_SERVICIO,
   zo.ZO_ESTADO,
   zo.ZO_ELIMINADO
FROM SSI_ZONA_INTERVENCION zo
WHERE zo.SI_ID_SERVICIO = 2
   AND TRIM(UPPER(zo.ZO_DESCRIPCION)) LIKE '%' || TRIM(UPPER('calla')) || '%'
ORDER BY zo.ZO_ID_ZONA
/

-- 1.2 TOTAL_CANDIDATOS: predicado exacto de la Fase 2 (EXISTS anidados).
--     Esperado: TOTAL_CANDIDATOS = filas afectadas de la Fase 2.
--     Si es 0: no ejecutar la Fase 2.
SELECT
   COUNT(*) AS TOTAL_CANDIDATOS
FROM SSI_DET_PATFAM dp
WHERE dp.DP_ELIMINADO = 1
   AND dp.TA_ID_TALLER IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_PATFAM pa
      JOIN SSI_POTENCIALES_FAMILIAS pf
         ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
      WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
         AND pf.SI_ID_SERVICIO = 2
         -- AND pf.ZO_ID_ZONA = 371 -- 371 | [CALLAO]
         AND pf.ZO_ID_ZONA = 376 -- 376	[LIMA NORTE]
         AND EXISTS (
            SELECT 1
            FROM SSI_PROG_TALLER_FAMILIAS ptf
            JOIN SSI_PROG_TALLERES pt
               ON pt.PT_ID_PROG_TALLER = ptf.PT_ID_PROG_TALLER
            WHERE ptf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
               AND pt.TA_ID_TALLER = dp.TA_ID_TALLER
               AND NVL(ptf.PD_ELIMINADO, 0) = 0
               AND NVL(pt.PT_ELIMINADO, 0) = 0
         )
   )
/

-- 1.3 Detalle de candidatos para revision y captura de IDs para la Fase 4.
--     GUARDAR este resultado ANTES de la Fase 2: los DP_ID_DET_PATFAM son la
--     unica base exacta del rollback. Filas esperadas = TOTAL_CANDIDATOS (1.2).
--     Si el numero de filas no coincide con 1.2: DETENER (gate 2).
SELECT
   dp.DP_ID_DET_PATFAM,
   pa.PF_ID_FAMILIA,
   dp.TA_ID_TALLER,
   dp.DP_FECHA_ELIMINA,
   pa.PA_ELIMINADO AS PA_ELIMINADO_PADRE,
   pf.PF_ELIMINADO AS PF_ELIMINADO_PADRE
FROM SSI_DET_PATFAM dp
JOIN SSI_PATFAM pa
   ON pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
JOIN SSI_POTENCIALES_FAMILIAS pf
   ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
   AND pf.SI_ID_SERVICIO = 2
   AND pf.ZO_ID_ZONA = :p_id_zona
WHERE dp.DP_ELIMINADO = 1
   AND dp.TA_ID_TALLER IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_PROG_TALLER_FAMILIAS ptf
      JOIN SSI_PROG_TALLERES pt
         ON pt.PT_ID_PROG_TALLER = ptf.PT_ID_PROG_TALLER
      WHERE ptf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND pt.TA_ID_TALLER = dp.TA_ID_TALLER
         AND NVL(ptf.PD_ELIMINADO, 0) = 0
         AND NVL(pt.PT_ELIMINADO, 0) = 0
   )
ORDER BY dp.DP_ID_DET_PATFAM
/

-- 1.4 Generador de sentencias de rollback (SOLO LECTURA; no ejecuta DML).
--     Ejecutar ANTES de la Fase 2. Devuelve texto de UPDATE, no lo ejecuta.
--     Predicado copiado del bloque EXISTS de 1.2 (mismos tokens).
--     Bloques de 300 IDs: evita ORA-01795 (IN) y ORA-01489 (LISTAGG > 4000 bytes).
--     GUARDAR TODAS las filas de salida FUERA del script: son las sentencias de
--     rollback de la Fase 4 (B). Cada fila es una sentencia UPDATE que hay que
--     ejecutar tal cual, seguida de una linea "/" (sin ";").
--     Gate: SUM(IDS_EN_BLOQUE) = TOTAL_CANDIDATOS (1.2) = filas de 1.3.
--     Si no coincide: DETENER y no ejecutar la Fase 2.
SELECT
   c.BLOQUE,
   COUNT(*) AS IDS_EN_BLOQUE,
   'UPDATE SSI_DET_PATFAM dp SET dp.DP_ELIMINADO = 1 WHERE dp.DP_ELIMINADO = 0 AND dp.DP_ID_DET_PATFAM IN ('
      || LISTAGG(c.DP_ID_DET_PATFAM, ',') WITHIN GROUP (ORDER BY c.DP_ID_DET_PATFAM)
      || ')' AS SENTENCIA_ROLLBACK
FROM (
   SELECT
      dp.DP_ID_DET_PATFAM,
      TRUNC((ROW_NUMBER() OVER (ORDER BY dp.DP_ID_DET_PATFAM) - 1) / 300) AS BLOQUE
   FROM SSI_DET_PATFAM dp
   WHERE dp.DP_ELIMINADO = 1
      AND dp.TA_ID_TALLER IS NOT NULL
      AND EXISTS (
         SELECT 1
         FROM SSI_PATFAM pa
         JOIN SSI_POTENCIALES_FAMILIAS pf
            ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
         WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
            AND pf.SI_ID_SERVICIO = 2
            AND pf.ZO_ID_ZONA = 371 -- 371 | [CALLAO]
            AND EXISTS (
               SELECT 1
               FROM SSI_PROG_TALLER_FAMILIAS ptf
               JOIN SSI_PROG_TALLERES pt
                  ON pt.PT_ID_PROG_TALLER = ptf.PT_ID_PROG_TALLER
               WHERE ptf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
                  AND pt.TA_ID_TALLER = dp.TA_ID_TALLER
                  AND NVL(ptf.PD_ELIMINADO, 0) = 0
                  AND NVL(pt.PT_ELIMINADO, 0) = 0
            )
      )
) c
GROUP BY c.BLOQUE
ORDER BY c.BLOQUE
/

-- =============================================================================
-- FASE 2 - UPDATE (solo despues de aprobar los gates de Fase 1)
--     Predicado identico a 1.2. Solo SET DP_ELIMINADO = 0.
--     Esperado: filas afectadas = TOTAL_CANDIDATOS (1.2).
-- =============================================================================
UPDATE SSI_DET_PATFAM dp
SET DP_ELIMINADO = 0
WHERE dp.DP_ELIMINADO = 1
   AND dp.TA_ID_TALLER IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_PATFAM pa
      JOIN SSI_POTENCIALES_FAMILIAS pf
         ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
      WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
         AND pf.SI_ID_SERVICIO = 2
         AND pf.ZO_ID_ZONA = :p_id_zona
         AND EXISTS (
            SELECT 1
            FROM SSI_PROG_TALLER_FAMILIAS ptf
            JOIN SSI_PROG_TALLERES pt
               ON pt.PT_ID_PROG_TALLER = ptf.PT_ID_PROG_TALLER
            WHERE ptf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
               AND pt.TA_ID_TALLER = dp.TA_ID_TALLER
               AND NVL(ptf.PD_ELIMINADO, 0) = 0
               AND NVL(pt.PT_ELIMINADO, 0) = 0
         )
   )
/

-- =============================================================================
-- FASE 3 - POSTVALIDACION (MISMA sesion, antes de decidir COMMIT/ROLLBACK)
--     Esperado: RESTANTES_ELIMINADOS = 0 con el mismo predicado de 1.2.
--     Un cero no prueba cuantos se restauraron: comparar las filas afectadas
--     de la Fase 2 con TOTAL_CANDIDATOS (1.2).
--     Despues de ROLLBACK ya no corresponde esperar cero.
-- =============================================================================
SELECT
   COUNT(*) AS RESTANTES_ELIMINADOS
FROM SSI_DET_PATFAM dp
WHERE dp.DP_ELIMINADO = 1
   AND dp.TA_ID_TALLER IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_PATFAM pa
      JOIN SSI_POTENCIALES_FAMILIAS pf
         ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
      WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
         AND pf.SI_ID_SERVICIO = 2
         AND pf.ZO_ID_ZONA = :p_id_zona
         AND EXISTS (
            SELECT 1
            FROM SSI_PROG_TALLER_FAMILIAS ptf
            JOIN SSI_PROG_TALLERES pt
               ON pt.PT_ID_PROG_TALLER = ptf.PT_ID_PROG_TALLER
            WHERE ptf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
               AND pt.TA_ID_TALLER = dp.TA_ID_TALLER
               AND NVL(ptf.PD_ELIMINADO, 0) = 0
               AND NVL(pt.PT_ELIMINADO, 0) = 0
         )
   )
/

-- =============================================================================
-- DECISION TRANSACCIONAL (tras FASE 3 y revision de gates)
--     Descomentar UNA sola linea. Si filas afectadas, TOTAL_CANDIDATOS y
--     RESTANTES_ELIMINADOS no cuadran, o hay duda: ROLLBACK.
-- =============================================================================
-- ! COMMIT;
-- ? ROLLBACK;

-- =============================================================================
-- FASE 4 - ROLLBACK (regreso al estado anterior)
--     Sin IDs pegados a mano. El rollback son las filas de 1.4 guardadas ANTES
--     de la Fase 2 (ver Gate 3 del header).
-- =============================================================================
-- A) ANTES de COMMIT: ROLLBACK revierte todo lo afectado por la Fase 2 en la
--    sesion. No requiere IDs. Descomentar solo esta linea si se decide revertir:
-- ? ROLLBACK;
--
-- B) DESPUES de COMMIT: ejecutar, en orden, TODAS las sentencias guardadas de
--    1.4 (una por bloque; cada una seguida de una linea "/") y luego COMMIT.
--    Filas afectadas acumuladas = TOTAL_CANDIDATOS (1.2).
--    COMMIT solo tras verificar ese acumulado (descomentar):
-- ! COMMIT;
--
--    Por que IDs y no el predicado inverso: tras el COMMIT, DP_ELIMINADO ya es 0
--    en los registros de la Fase 2. Un predicado inverso (DP_ELIMINADO = 0 +
--    familia + taller) alcanzaria tambien registros que ya estaban activos antes
--    de la Fase 2 o que fueron restaurados por 006/007.
--    Si la Fase 2 se ejecuto sin guardar la salida de 1.4, NO reconstruir por
--    predicado: detener y devolver el caso al principal.
--
-- B.2 Validacion sin IDs (despues de B): volver a ejecutar 1.2.
--     Debe devolver el TOTAL_CANDIDATOS original (los registros reaparecen como
--     candidatos). Si cambia, hubo escrituras concurrentes: revisar antes de cerrar.
-- =============================================================================
