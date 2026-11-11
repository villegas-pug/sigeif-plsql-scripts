-- =============================================================================
-- Tipo    : DML (UPDATE)
-- Nombre  : 013_potenciales_familias_eliminadas_update.sql
-- Propósito: Habilitar potenciales familias PUNCHE eliminadas lógicamente en
--            SSI_POTENCIALES_FAMILIAS (PF_ELIMINADO = 0), identificadas por
--            servicio (SI_ID_SERVICIO = 2) y por código de familia
--            (SSI_CODIGOS_FAMILIAS.CF_CODIGO). Se limpia la auditoría de
--            eliminación (PF_USU_ELIMINA, PF_FEC_ELIMINA) y se registra la
--            actualización.
-- Autor   : [ REEMPLAZAR: nombre del autor ]
-- Fecha   : 2026-11-02
-- =============================================================================
-- Binds requeridos:
--   :p_usuario_actualiza  NUMBER -> ID del usuario que habilita la familia
-- Marcadores a reemplazar (no son binds):
--   '<codigo_N>'          -> CF_CODIGO de familia a habilitar.
--                            Reemplazar en TODAS las secciones (1.1, 1.2,
--                            1.3, 2 y 3) con la misma lista.
-- =============================================================================
-- Inferencias de JOIN (NO FK confirmadas; el catálogo no lista FK):
--   * cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA y cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
--     (mismo patrón que 009_familias_integrantes_select.sql y 011/012).
-- =============================================================================
-- Notas de implementación:
--   * El UPDATE actúa sobre la cabecera de la familia (PF_ELIMINADO). No
--     restaura SSI_CODIGOS_FAMILIAS, integrantes ni tablas dependientes.
--   * Predicado idéntico en 1.2 y en el UPDATE (bloque EXISTS). Esperado: el
--     conteo de 1.2 = filas afectadas (SQL%ROWCOUNT).
--   * Idempotente: solo se consideran familias con PF_ELIMINADO = 1; una
--     segunda ejecución afecta 0 filas.
--   * NO se modifican PF_ESTADO, PF_ESTADO_FAMILIA ni campos de egreso,
--     aprobación o derivación.
--   * COMMIT/ROLLBACK comentados: decidir tras revisar la verificación (3).
-- =============================================================================
-- Riesgos:
--   * Se pierde la auditoría de eliminación (PF_USU_ELIMINA, PF_FEC_ELIMINA).
--     Respaldar el resultado de 1.1 antes de ejecutar.
--   * Si la zona de la familia (SSI_ZONA_INTERVENCION.ZO_ELIMINADO) sigue
--     eliminada, la familia no aparecerá en consultas que unan a la zona.
--     Coordinar con 012_zonas_intervencion_eliminadas_update.sql.
--   * Posibles full table scans en SSI_CODIGOS_FAMILIAS y
--     SSI_POTENCIALES_FAMILIAS; filtrar siempre por SI_ID_SERVICIO = 2.
--   * No se han confirmado triggers ni consumidores sobre
--     SSI_POTENCIALES_FAMILIAS; revisar antes de ejecutar.
--   * Si quedan marcadores '<codigo_N>' sin reemplazar, el UPDATE afecta 0
--     filas (no hay CF_CODIGO con ese literal); aun así, reemplazarlos.
-- =============================================================================

-- =============================================================================
-- * 1. PREVALIDACIÓN (ejecutar ANTES del UPDATE, solo lectura)
-- =============================================================================

-- * 1.1 Familias candidatas por código, con su estado actual
--     Esperado: una fila por familia y código. Revisar PF_ELIMINADO y la zona.
--     Si devuelve 0 filas -> ningún código de la lista corresponde a una
--     familia PUNCHE: ABORTAR.
SELECT
   pf.PF_ID_FAMILIA,
   cf.CF_CODIGO,
   pf.ZO_ID_ZONA,
   pf.SI_ID_SERVICIO,
   pf.PF_ESTADO,
   pf.PF_ELIMINADO,
   pf.PF_USU_ELIMINA,
   pf.PF_FEC_ELIMINA
FROM SSI_POTENCIALES_FAMILIAS pf
JOIN SSI_CODIGOS_FAMILIAS cf
   ON cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
   AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
WHERE
   pf.SI_ID_SERVICIO = 2 -- * PUNCHE
   -- AND pf.PF_ELIMINADO = 1
   AND cf.CF_CODIGO IN (
      '150143-8-0135'
   )
ORDER BY
   cf.CF_CODIGO
/

-- * 1.2 Conteo de familias que el UPDATE afectará
--     Esperado: TOTAL_FAMILIAS_A_AFECTAR = número de familias eliminadas de 1.1.
--     Si es 0 -> ABORTAR.
SELECT
   COUNT(DISTINCT pf.PF_ID_FAMILIA) AS TOTAL_FAMILIAS_A_AFECTAR
FROM SSI_POTENCIALES_FAMILIAS pf
WHERE
   pf.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND pf.PF_ELIMINADO = 1
   AND EXISTS (
      SELECT 1
      FROM SSI_CODIGOS_FAMILIAS cf
      WHERE
         cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
         AND cf.CF_CODIGO IN (
            '150143-8-0135'
         )
   )
/

-- * 1.3 Control de códigos: estado de cada código de la lista
--     Esperado: cada código aparece con su familia y PF_ELIMINADO = 1.
--     Un código sin fila (typo) o con PF_ELIMINADO = 0 no debe habilitar
--     ninguna familia: revisar antes de ejecutar el UPDATE.
SELECT
   cf.CF_CODIGO,
   cf.PF_ID_FAMILIA,
   pf.PF_ELIMINADO
FROM SSI_CODIGOS_FAMILIAS cf
LEFT JOIN SSI_POTENCIALES_FAMILIAS pf
   ON pf.PF_ID_FAMILIA = cf.PF_ID_FAMILIA
   AND pf.SI_ID_SERVICIO = cf.SI_ID_SERVICIO
WHERE
   cf.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND cf.CF_CODIGO IN (
      '150143-8-0135'
   )
ORDER BY
   cf.CF_CODIGO
/


-- =============================================================================
-- * 2. UPDATE (habilitación lógica de familias)
--     Esperado: TOTAL_FAMILIAS_A_AFECTAR (1.2) filas afectadas.
-- =============================================================================
UPDATE SSI_POTENCIALES_FAMILIAS pf
SET
   pf.PF_ELIMINADO     = 0,
   pf.PF_USU_ELIMINA   = NULL,
   pf.PF_FEC_ELIMINA   = NULL,
   pf.PF_USU_ACTUALIZA = 1,
   pf.PF_FEC_ACTUALIZA = SYSDATE
WHERE
   pf.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND pf.PF_ELIMINADO = 1
   AND EXISTS (
      SELECT 1
      FROM SSI_CODIGOS_FAMILIAS cf
      WHERE
         cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
         AND cf.CF_CODIGO IN (
            '050101-1-0016'
         )
   )
/

-- ! COMMIT;
-- ? ROLLBACK;


-- =============================================================================
-- * 3. VERIFICACIÓN POST-UPDATE (ejecutar DESPUÉS, solo lectura)
--     Esperado: TOTAL_HABILITADAS = TOTAL_FAMILIAS_A_AFECTAR (1.2), con
--     PF_ELIMINADO = 0, auditoría de eliminación en NULL y PF_FEC_ACTUALIZA
--     de hoy. Si el conteo no coincide -> revisar antes de COMMIT.
-- =============================================================================
SELECT
   COUNT(DISTINCT pf.PF_ID_FAMILIA) AS TOTAL_HABILITADAS
FROM SSI_POTENCIALES_FAMILIAS pf
WHERE
   pf.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND pf.PF_ELIMINADO = 0
   AND pf.PF_USU_ELIMINA IS NULL
   AND pf.PF_FEC_ELIMINA IS NULL
   AND pf.PF_USU_ACTUALIZA = :p_usuario_actualiza
   AND pf.PF_FEC_ACTUALIZA >= TRUNC(SYSDATE)
   AND EXISTS (
      SELECT 1
      FROM SSI_CODIGOS_FAMILIAS cf
      WHERE
         cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
         AND cf.CF_CODIGO IN (
            '<codigo_1>',
            '<codigo_2>'
         )
   )
/
