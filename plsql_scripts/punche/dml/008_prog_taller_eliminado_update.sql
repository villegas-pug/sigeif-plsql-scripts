-- =============================================================================
-- Tipo    : DML (UPDATE)
-- Nombre  : 008_prog_taller_eliminado_update.sql
-- Propósito: Eliminación lógica de una programación de taller PUNCHE en
--            SSI_PROG_TALLERES (PT_ELIMINADO = 1) con trazabilidad del usuario
--            y la fecha de eliminación.
-- Autor   : [ REEMPLAZAR: nombre del autor ]
-- Fecha   : 2026-10-09
-- =============================================================================
-- Binds requeridos:
--   :p_id_prog_taller    NUMBER  -> PT_ID_PROG_TALLER (PK) a eliminar
--   :p_usuario_elimina   NUMBER  -> ID del usuario que elimina
-- =============================================================================
-- Notas de implementación:
--   * Un solo UPDATE por PK. Esperado: 1 fila afectada (SQL%ROWCOUNT = 1).
--   * El filtro NVL(PT_ELIMINADO,0) = 0 evita re-eliminar y sobrescribir la
--     auditoría de una programación ya eliminada (idempotente: 0 filas).
--   * NO se modifica PT_ESTADO (decisión del solicitante).
--   * RIESGO: es una eliminación lógica solo sobre la cabecera. Las tablas
--     hijas NO se marcan; por ejemplo SSI_PROG_TALLER_FAMILIAS (FK lógica
--     PT_ID_PROG_TALLER, con PD_ELIMINADO/PD_ESTADO propios) conservará
--     PD_ELIMINADO = 0. Igual ocurre con cualquier otra tabla dependiente
--     (fechas, participantes) cuya relación no fue verificada en el catálogo
--     para este script. Las consultas que lean hijas sin unir a la cabecera
--     filtrando PT_ELIMINADO = 0 seguirán mostrando esos registros.
--   * Si se requiere propagar la baja a las hijas, generar un script aparte
--     (hijos primero, luego padre) tras confirmar tablas y columnas.
--   * COMMIT/ROLLBACK comentados: decidir tras revisar la validación posterior.
-- =============================================================================

-- =============================================================================
-- * 1. VALIDACIÓN PREVIA (ejecutar ANTES del UPDATE, solo lectura)
-- =============================================================================

-- * 1.1 V1: Existencia y estado actual de la programación objetivo
--     Esperado: 1 fila con PT_ELIMINADO = 0 (o NULL).
--     Si devuelve 0 filas (ID inexistente) o PT_ELIMINADO = 1 -> ABORTAR.
SELECT
   pt.PT_ID_PROG_TALLER,
   pt.TA_ID_TALLER,
   pt.UO_ID_UNIDADORG,
   pt.PT_TEMA,
   pt.PT_FEC_HORA_INI,
   pt.PT_FEC_HORA_FIN,
   pt.PT_ESTADO,
   pt.PT_ELIMINADO,
   pt.PT_USUARIO_ELIMINA,
   pt.PT_FECHA_ELIMINA
FROM SSI_PROG_TALLERES pt
WHERE
   -- pt.PT_ID_PROG_TALLER = :p_id_prog_taller
   pt.PT_ID_PROG_TALLER = 346
/

-- * 1.2 V2: Conteo de filas que el UPDATE afectará
--     Esperado: TOTAL_A_AFECTAR = 1. Si es 0 o > 1 -> ABORTAR.
SELECT
   COUNT(1) AS TOTAL_A_AFECTAR
FROM SSI_PROG_TALLERES pt
WHERE
   pt.PT_ID_PROG_TALLER = :p_id_prog_taller
   AND NVL(pt.PT_ELIMINADO, 0) = 0
/

-- * 1.3 V3: Impacto en hijas confirmadas (NO se modifican en este script)
--     Informativo: filas vigentes de SSI_PROG_TALLER_FAMILIAS que quedarán
--     asociadas a una cabecera eliminada.
SELECT
   COUNT(1) AS TOTAL_FAMILIAS_VIGENTES
FROM SSI_PROG_TALLER_FAMILIAS pd
WHERE
   pd.PT_ID_PROG_TALLER = :p_id_prog_taller
   AND NVL(pd.PD_ELIMINADO, 0) = 0
/


-- =============================================================================
-- * 2. UPDATE (eliminación lógica)
--     Esperado: 1 fila afectada (SQL%ROWCOUNT = 1).
-- =============================================================================
UPDATE SSI_PROG_TALLERES pt
SET
   pt.PT_ELIMINADO       = 1,
   pt.PT_USUARIO_ELIMINA = :p_usuario_elimina,
   pt.PT_FECHA_ELIMINA   = SYSDATE
WHERE
   pt.PT_ID_PROG_TALLER = :p_id_prog_taller
   AND NVL(pt.PT_ELIMINADO, 0) = 0
/

-- ! COMMIT;
-- ? ROLLBACK;


-- =============================================================================
-- * 3. VALIDACIÓN POST-UPDATE (ejecutar DESPUÉS, solo lectura)
--     Esperado: 1 fila con PT_ELIMINADO = 1, PT_USUARIO_ELIMINA = usuario
--     indicado, PT_FECHA_ELIMINA con la fecha actual y PT_ESTADO sin cambios.
-- =============================================================================
SELECT
   pt.PT_ID_PROG_TALLER,
   pt.PT_ESTADO,
   pt.PT_ELIMINADO,
   pt.PT_USUARIO_ELIMINA,
   pt.PT_FECHA_ELIMINA
FROM SSI_PROG_TALLERES pt
WHERE
   pt.PT_ID_PROG_TALLER = :p_id_prog_taller
   AND pt.PT_ELIMINADO = 1
/
