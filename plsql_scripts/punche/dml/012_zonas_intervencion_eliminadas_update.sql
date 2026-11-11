-- =============================================================================
-- Tipo    : DML (UPDATE)
-- Nombre  : 012_zonas_intervencion_eliminadas_update.sql
-- Propósito: Habilitar zonas de intervención PUNCHE eliminadas lógicamente
--            en SSI_ZONA_INTERVENCION (ZO_ELIMINADO = 0), identificadas por
--            servicio (SI_ID_SERVICIO = 2) y por código de familia
--            (SSI_CODIGOS_FAMILIAS.CF_CODIGO) de las familias de la zona.
--            Se limpia la auditoría de eliminación (ZO_USU_ELIMINA,
--            ZO_FEC_ELIMINA) y se registra la actualización.
-- Autor   : [ REEMPLAZAR: nombre del autor ]
-- Fecha   : 2026-11-02
-- =============================================================================
-- Binds requeridos:
--   :p_usuario_actualiza  NUMBER -> ID del usuario que habilita la zona
-- Marcadores a reemplazar (no son binds):
--   '<codigo_N>'          -> CF_CODIGO de familia que identifica la zona.
--                            Reemplazar en TODAS las secciones (1.1, 1.2,
--                            1.3, 2 y 3) con la misma lista.
-- =============================================================================
-- Inferencias de JOIN (NO FK confirmadas; el catálogo no lista FK):
--   * pf.PF_ID_FAMILIA = cf.PF_ID_FAMILIA y pf.SI_ID_SERVICIO = cf.SI_ID_SERVICIO
--     (mismo patrón que 009_familias_integrantes_select.sql y 011).
--   * pf.ZO_ID_ZONA = z.ZO_ID_ZONA (mismo nombre y tipo NUMBER).
-- =============================================================================
-- Notas de implementación:
--   * El UPDATE habilita la ZONA COMPLETA si al menos una familia de la lista
--     pertenece a ella; no solo las familias listadas.
--   * Predicado idéntico en 1.2 y en el UPDATE (bloque EXISTS). Esperado: el
--     conteo de 1.2 = filas afectadas (SQL%ROWCOUNT).
--   * Idempotente: solo se consideran zonas con ZO_ELIMINADO = 1; una segunda
--     ejecución afecta 0 filas.
--   * NO se modifican ZO_ESTADO, ZO_DESCRIPCION ni otras columnas.
--   * NO se restauran familias (PF_ELIMINADO), subzonas ni tablas dependientes.
--   * COMMIT/ROLLBACK comentados: decidir tras revisar la verificación (3).
-- =============================================================================
-- Riesgos:
--   * Se pierde la auditoría de eliminación (ZO_USU_ELIMINA, ZO_FEC_ELIMINA).
--     Respaldar el resultado de 1.1 antes de ejecutar.
--   * Posibles full table scans en SSI_CODIGOS_FAMILIAS y
--     SSI_POTENCIALES_FAMILIAS; filtrar siempre por SI_ID_SERVICIO = 2.
--   * No se han confirmado triggers ni consumidores sobre
--     SSI_ZONA_INTERVENCION; revisar antes de ejecutar.
--   * Si la lista contiene un código que pertenece a una zona que no debe
--     habilitarse, esa zona se habilitará igualmente. Validar en 1.1.
--   * Si quedan marcadores '<codigo_N>' sin reemplazar, el UPDATE afecta 0
--     filas (no hay CF_CODIGO con ese literal); aun así, reemplazarlos.
-- =============================================================================

-- =============================================================================
-- * 1. PREVALIDACIÓN (ejecutar ANTES del UPDATE, solo lectura)
-- =============================================================================

-- * 1.1 Zonas eliminadas candidatas y códigos de familia que las identifican
--     Esperado: una fila por zona. Revisar ZO_DESCRIPCION y los códigos.
--     Si devuelve 0 filas -> ningún código de la lista está en una zona
--     eliminada de PUNCHE: ABORTAR.
SELECT
   z.ZO_ID_ZONA,
   z.ZO_DESCRIPCION,
   z.SI_ID_SERVICIO,
   z.ZO_ESTADO,
   z.ZO_ELIMINADO,
   z.ZO_USU_ELIMINA,
   z.ZO_FEC_ELIMINA,
   COUNT(DISTINCT cf.CF_CODIGO) AS TOTAL_CODIGOS_COINCIDENTES
FROM SSI_ZONA_INTERVENCION z
JOIN SSI_POTENCIALES_FAMILIAS pf
   ON pf.ZO_ID_ZONA = z.ZO_ID_ZONA
   AND pf.SI_ID_SERVICIO = 2 -- * PUNCHE
JOIN SSI_CODIGOS_FAMILIAS cf
   ON cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
   AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
WHERE
   z.SI_ID_SERVICIO = 2 -- * PUNCHE
   -- AND z.ZO_ELIMINADO = 1
   AND cf.CF_CODIGO IN (
      '150143-8-0135'
   )
GROUP BY
   z.ZO_ID_ZONA,
   z.ZO_DESCRIPCION,
   z.SI_ID_SERVICIO,
   z.ZO_ESTADO,
   z.ZO_ELIMINADO,
   z.ZO_USU_ELIMINA,
   z.ZO_FEC_ELIMINA
ORDER BY
   z.ZO_ID_ZONA
/

-- * 1.2 Conteo de zonas que el UPDATE afectará
--     Esperado: TOTAL_ZONAS_A_AFECTAR = número de filas de 1.1. Si es 0 -> ABORTAR.
SELECT
   COUNT(DISTINCT z.ZO_ID_ZONA) AS TOTAL_ZONAS_A_AFECTAR
FROM SSI_ZONA_INTERVENCION z
WHERE
   z.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND z.ZO_ELIMINADO = 1
   AND EXISTS (
      SELECT 1
      FROM SSI_POTENCIALES_FAMILIAS pf
      JOIN SSI_CODIGOS_FAMILIAS cf
         ON cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
      WHERE
         pf.ZO_ID_ZONA = z.ZO_ID_ZONA
         AND pf.SI_ID_SERVICIO = 2 -- * PUNCHE
         AND cf.CF_CODIGO IN (
            '<codigo_1>',
            '<codigo_2>'
         )
   )
/

-- * 1.3 Control de códigos: estado de cada código de la lista
--     Esperado: cada código de la lista aparece con su zona y ZO_ELIMINADO = 1.
--     Un código sin fila (typo) o con ZO_ELIMINADO = 0 no debe habilitar
--     ninguna zona: revisar antes de ejecutar el UPDATE.
SELECT
   cf.CF_CODIGO,
   cf.PF_ID_FAMILIA,
   pf.ZO_ID_ZONA,
   z.ZO_ELIMINADO
FROM SSI_CODIGOS_FAMILIAS cf
LEFT JOIN SSI_POTENCIALES_FAMILIAS pf
   ON pf.PF_ID_FAMILIA = cf.PF_ID_FAMILIA
   AND pf.SI_ID_SERVICIO = cf.SI_ID_SERVICIO
LEFT JOIN SSI_ZONA_INTERVENCION z
   ON z.ZO_ID_ZONA = pf.ZO_ID_ZONA
WHERE
   cf.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND cf.CF_CODIGO IN (
      '<codigo_1>',
      '<codigo_2>'
   )
ORDER BY
   cf.CF_CODIGO
/


-- =============================================================================
-- * 2. UPDATE (habilitación lógica de zonas)
--     Esperado: TOTAL_ZONAS_A_AFECTAR (1.2) filas afectadas.
-- =============================================================================
UPDATE SSI_ZONA_INTERVENCION z
SET
   z.ZO_ELIMINADO     = 0,
   z.ZO_USU_ELIMINA   = NULL,
   z.ZO_FEC_ELIMINA   = NULL,
   z.ZO_USU_ACTUALIZA = :p_usuario_actualiza,
   z.ZO_FEC_ACTUALIZA = SYSDATE
WHERE
   z.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND z.ZO_ELIMINADO = 1
   AND EXISTS (
      SELECT 1
      FROM SSI_POTENCIALES_FAMILIAS pf
      JOIN SSI_CODIGOS_FAMILIAS cf
         ON cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
      WHERE
         pf.ZO_ID_ZONA = z.ZO_ID_ZONA
         AND pf.SI_ID_SERVICIO = 2 -- * PUNCHE
         AND cf.CF_CODIGO IN (
            '<codigo_1>',
            '<codigo_2>'
         )
   )
/

-- ! COMMIT;
-- ? ROLLBACK;


-- =============================================================================
-- * 3. VERIFICACIÓN POST-UPDATE (ejecutar DESPUÉS, solo lectura)
--     Esperado: TOTAL_HABILITADAS = TOTAL_ZONAS_A_AFECTAR (1.2), con
--     ZO_ELIMINADO = 0, auditoría de eliminación en NULL y ZO_FEC_ACTUALIZA
--     de hoy. Si el conteo no coincide -> revisar antes de COMMIT.
-- =============================================================================
SELECT
   COUNT(DISTINCT z.ZO_ID_ZONA) AS TOTAL_HABILITADAS
FROM SSI_ZONA_INTERVENCION z
WHERE
   z.SI_ID_SERVICIO = 2 -- * PUNCHE
   AND z.ZO_ELIMINADO = 0
   AND z.ZO_USU_ELIMINA IS NULL
   AND z.ZO_FEC_ELIMINA IS NULL
   AND z.ZO_USU_ACTUALIZA = :p_usuario_actualiza
   AND z.ZO_FEC_ACTUALIZA >= TRUNC(SYSDATE)
   AND EXISTS (
      SELECT 1
      FROM SSI_POTENCIALES_FAMILIAS pf
      JOIN SSI_CODIGOS_FAMILIAS cf
         ON cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
         AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
      WHERE
         pf.ZO_ID_ZONA = z.ZO_ID_ZONA
         AND pf.SI_ID_SERVICIO = 2 -- * PUNCHE
         AND cf.CF_CODIGO IN (
            '<codigo_1>',
            '<codigo_2>'
         )
   )
/
