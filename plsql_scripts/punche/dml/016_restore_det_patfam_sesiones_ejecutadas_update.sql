-- =============================================================================
-- Tipo     : DML (UPDATE) - restauracion logica
-- Nombre   : 016_restore_det_patfam_sesiones_ejecutadas_update.sql
-- Propósito: Restaurar DP_ELIMINADO de 1 a 0 en SSI_DET_PATFAM de SESIONES
--            (SE_ID_SESION no nulo) que estan eliminados pero tienen una
--            ejecucion vigente en SSI_EJECUCION_SESIONES. Servicio PUNCHE
--            (SI_ID_SERVICIO = 2) y zona indicada por bind.
--            Analogo de 015 (talleres programados) para sesiones.
-- Autor    : [ REEMPLAZAR: nombre del autor ]
-- Fecha    : 2026-11-11
-- Fuente   : plsql_scripts/oracle_schema_tables_catalog.md
--            SSI_DET_PATFAM ~17249, SSI_EJECUCION_SESIONES ~17285,
--            SSI_PATFAM ~17568, SSI_POTENCIALES_FAMILIAS ~17587,
--            SSI_ZONA_INTERVENCION ~17911.
-- Estilo   : 015 (estructura, gates y fases). Columnas explicitas, sin codigos fijos.
-- =============================================================================
-- Alcance:
--   - SET exclusivo de DP_ELIMINADO (1 -> 0). No se modifican DP_ESTADO,
--     DP_USUARIO_ELIMINA, DP_FECHA_ELIMINA, DP_USU_MODIFICA ni
--     DP_FECHA_MODIFICA.
--   - Ejecucion vigente: ES_ESTADO = 1 AND ES_ELIMINADO = 0 (criterio estricto;
--     NO se mira ES_REALIZO_SESION).
--   - Vinculo INFERIDO (no FK listada en el catalogo):
--       SSI_EJECUCION_SESIONES.DP_ID_DET_PATFAM -> SSI_DET_PATFAM.DP_ID_DET_PATFAM
--         (inferido ~98%: ddl_ssi_inabif_v1.sql:910 declara
--          FK_SSI_EJECUCION_SESIONES_1 hacia SSI_DET_PATFAM; el catalogo no
--          lista FK)
--       SSI_DET_PATFAM.PA_ID_PATFAM  -> SSI_PATFAM.PA_ID_PATFAM
--       SSI_PATFAM.PF_ID_FAMILIA     -> SSI_POTENCIALES_FAMILIAS.PF_ID_FAMILIA
--     El vinculo es SOLO por DP_ID_DET_PATFAM: NO se exige que
--     SSI_EJECUCION_SESIONES.SE_ID_SESION = SSI_DET_PATFAM.SE_ID_SESION.
--   - Detalles de taller (dp.SE_ID_SESION IS NULL) quedan FUERA: los cubre 015.
--     Un detalle con sesion y taller a la vez puede aparecer en 015 y en este
--     script; el segundo en ejecutarse dara 0 filas para ese registro.
--   - Predicado con EXISTS (no JOIN) para la ejecucion: evita multiplicar filas
--     cuando hay varias ejecuciones vigentes por detalle. En 1.3 los JOIN a
--     SSI_PATFAM y SSI_POTENCIALES_FAMILIAS solo exponen columnas del padre;
--     sus filtros replican el predicado.
-- Binds (cargar en el cliente; sin sustitucion textual):
--   :p_nombre_zona VARCHAR2 : nombre (parcial) de la zona PUNCHE. Solo en 1.1.
--   :p_id_zona     NUMBER   : ZO_ID_ZONA confirmado en 1.1. Usado en 1.2, 1.3,
--                             1.4, Fase 2 y Fase 3.
-- Gates MANUALES (ejecutar por fases; NO ejecutar el archivo completo):
--   1. 1.1 debe devolver exactamente 1 fila. 0 o mas de 1: DETENER.
--   2. Filas de 1.3 = TOTAL_CANDIDATOS de 1.2. Si no coinciden: DETENER
--      (multiplicidad no esperada en SSI_PATFAM o SSI_POTENCIALES_FAMILIAS).
--   3. Guardar la salida COMPLETA de 1.4 (todas las filas) FUERA de este script
--      ANTES de la Fase 2. Esas filas son el rollback (ver Fase 4).
--   4. Revisar PA_ELIMINADO_PADRE y PF_ELIMINADO_PADRE de 1.3 (informativos).
--      Decision del usuario: SE RESTAURAN tambien los detalles con padre eliminado.
--   5. Aprobar TOTAL_CANDIDATOS de 1.2. Si es 0, no ejecutar la Fase 2.
--   6. Filas afectadas de la Fase 2 = TOTAL_CANDIDATOS (1.2) = SUM(IDS_EN_BLOQUE)
--      de 1.4. Fase 3 en la misma sesion. Solo despues decidir COMMIT o ROLLBACK.
-- Advertencias:
--   - PADRES ELIMINADOS: el predicado NO filtra PA_ELIMINADO (SSI_PATFAM) ni
--     PF_ELIMINADO (SSI_POTENCIALES_FAMILIAS). Por decision del usuario, un
--     detalle con padre eliminado SI se restaura (igual que 015). Verificar el
--     conteo en 1.3 (columnas PA_ELIMINADO_PADRE y PF_ELIMINADO_PADRE).
--   - Triggers, PK, FK e indices de estas tablas NO estan verificados en el
--     catalogo. Las uniones son las aprobadas, no relaciones confirmadas.
--   - Posibles full table scans sobre SSI_DET_PATFAM y SSI_EJECUCION_SESIONES:
--     indices no verificados.
--   - Evitar concurrencia: los SELECTs previos no bloquean candidatos.
--     Mantener autocommit desactivado.
--   - Hijas no modificadas: SSI_EJECUCION_SESIONES no se toca (solo se consulta).
--   - Cada sentencia termina en "/" sin ";" (convencion de 015) para evitar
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
   -- AND TRIM(UPPER(zo.ZO_DESCRIPCION)) LIKE '%' || TRIM(UPPER('norte')) || '%'
   AND TRIM(UPPER(zo.ZO_DESCRIPCION)) LIKE '%' || TRIM(UPPER('call')) || '%'
ORDER BY zo.ZO_ID_ZONA
/

-- 1.2 TOTAL_CANDIDATOS: predicado exacto de la Fase 2.
--     Esperado: TOTAL_CANDIDATOS = filas afectadas de la Fase 2.
--     Si es 0: no ejecutar la Fase 2.
SELECT
   COUNT(*) AS TOTAL_CANDIDATOS
FROM SSI_DET_PATFAM dp
WHERE dp.DP_ELIMINADO = 1
   AND dp.SE_ID_SESION IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_PATFAM pa
      JOIN SSI_POTENCIALES_FAMILIAS pf ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
      WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
         AND pf.SI_ID_SERVICIO = 2
         -- AND pf.ZO_ID_ZONA = 376 -- 376	[LIMA NORTE]
         AND pf.ZO_ID_ZONA = 371 -- 371	[CALLAO]
   )
   AND EXISTS (
      SELECT 1
      FROM SSI_EJECUCION_SESIONES es
      WHERE es.DP_ID_DET_PATFAM = dp.DP_ID_DET_PATFAM
         AND es.ES_ESTADO = 1
         AND es.ES_ELIMINADO = 0
   )
/

-- 1.3 Detalle de candidatos para revision y captura de IDs para la Fase 4.
--     GUARDAR este resultado ANTES de la Fase 2: los DP_ID_DET_PATFAM son la
--     unica base exacta del rollback. Filas esperadas = TOTAL_CANDIDATOS (1.2).
--     Si el numero de filas no coincide con 1.2: DETENER (gate 2).
SELECT
   dp.DP_ID_DET_PATFAM,
   pa.PF_ID_FAMILIA,
   dp.SE_ID_SESION,
   dp.DP_FECHA_ELIMINA,
   pa.PA_ELIMINADO AS PA_ELIMINADO_PADRE,
   pf.PF_ELIMINADO AS PF_ELIMINADO_PADRE
FROM SSI_DET_PATFAM dp
JOIN SSI_PATFAM pa
   ON pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
JOIN SSI_POTENCIALES_FAMILIAS pf
   ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
   AND pf.SI_ID_SERVICIO = 2
   AND pf.ZO_ID_ZONA = 371 -- 371	[CALLAO]
WHERE dp.DP_ELIMINADO = 1
   AND dp.SE_ID_SESION IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_EJECUCION_SESIONES es
      WHERE es.DP_ID_DET_PATFAM = dp.DP_ID_DET_PATFAM
         AND es.ES_ESTADO = 1
         AND es.ES_ELIMINADO = 0
   )
ORDER BY dp.DP_ID_DET_PATFAM
/

-- 1.4 Generador de sentencias de rollback (SOLO LECTURA; no ejecuta DML).
--     Ejecutar ANTES de la Fase 2. Devuelve texto de UPDATE, no lo ejecuta.
--     Predicado copiado de 1.2 (mismos tokens).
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
      AND dp.SE_ID_SESION IS NOT NULL
      AND EXISTS (
         SELECT 1
         FROM SSI_PATFAM pa
         JOIN SSI_POTENCIALES_FAMILIAS pf ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
         WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
            AND pf.SI_ID_SERVICIO = 2
            AND pf.ZO_ID_ZONA = 371 -- 371	[CALLAO]
      )
      AND EXISTS (
         SELECT 1
         FROM SSI_EJECUCION_SESIONES es
         WHERE es.DP_ID_DET_PATFAM = dp.DP_ID_DET_PATFAM
            AND es.ES_ESTADO = 1
            AND es.ES_ELIMINADO = 0
      )
) c
GROUP BY c.BLOQUE
ORDER BY c.BLOQUE
/

-- ? ROLLBACK → UPDATE SSI_DET_PATFAM dp SET dp.DP_ELIMINADO = 1 WHERE dp.DP_ELIMINADO = 0 AND dp.DP_ID_DET_PATFAM IN (22919,34396)

-- =============================================================================
-- FASE 2 - UPDATE (solo despues de aprobar los gates de Fase 1)
--     Predicado identico a 1.2. Solo SET DP_ELIMINADO = 0.
--     Esperado: filas afectadas = TOTAL_CANDIDATOS (1.2).
-- =============================================================================
UPDATE SSI_DET_PATFAM dp
SET DP_ELIMINADO = 0
WHERE dp.DP_ELIMINADO = 1
   AND dp.SE_ID_SESION IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_PATFAM pa
      JOIN SSI_POTENCIALES_FAMILIAS pf ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
      WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
         AND pf.SI_ID_SERVICIO = 2
         AND pf.ZO_ID_ZONA = 371 -- 371	[CALLAO]
   )
   AND EXISTS (
      SELECT 1
      FROM SSI_EJECUCION_SESIONES es
      WHERE es.DP_ID_DET_PATFAM = dp.DP_ID_DET_PATFAM
         AND es.ES_ESTADO = 1
         AND es.ES_ELIMINADO = 0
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
   AND dp.SE_ID_SESION IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_PATFAM pa
      JOIN SSI_POTENCIALES_FAMILIAS pf ON pf.PF_ID_FAMILIA = pa.PF_ID_FAMILIA
      WHERE pa.PA_ID_PATFAM = dp.PA_ID_PATFAM
         AND pf.SI_ID_SERVICIO = 2
         AND pf.ZO_ID_ZONA = 371
   )
   AND EXISTS (
      SELECT 1
      FROM SSI_EJECUCION_SESIONES es
      WHERE es.DP_ID_DET_PATFAM = dp.DP_ID_DET_PATFAM
         AND es.ES_ESTADO = 1
         AND es.ES_ELIMINADO = 0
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
--    sesion + ejecucion vigente + zona) alcanzaria tambien registros que ya
--    estaban activos antes de la Fase 2.
--    Si la Fase 2 se ejecuto sin guardar la salida de 1.4, NO reconstruir por
--    predicado: detener y devolver el caso al principal.
--
-- B.2 Validacion sin IDs (despues de B): volver a ejecutar 1.2.
--     Debe devolver el TOTAL_CANDIDATOS original (los registros reaparecen como
--     candidatos). Si cambia, hubo escrituras concurrentes: revisar antes de cerrar.
-- =============================================================================
