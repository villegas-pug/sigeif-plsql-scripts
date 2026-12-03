/* =====================================================================
 * Cleanup: EDUCALLE (ID_SERVICIO_PADRE = 5)
 * ---------------------------------------------------------------------
 * Propósito : Eliminación física de respuestas (detalle) y cabeceras de
 *             anexos del servicio EDUCALLE, filtrando por
 *             SSI_ANEXO.ID_SERVICIO_PADRE = 5.
 *
 *             Tablas afectadas (SOLO ESTAS TRES):
 *               - SSI_ANEXOS_RESPUESTAS_V2  (detalle / hijo)
 *               - SSI_ANEXOS_CABECERA       (cabecera / padre)
 *               - SSI_ESP_INTERVENCION      (espacios de intervención, filtrado
 *                                            por ID_SERVICIO_PADRE = 5)
 *
 *             SSI_ANEXOS_CABECERA.ID_ESP_INTERV referencia a
 *             SSI_ESP_INTERVENCION sin FK declarada en DDL; por ello los
 *             espacios se eliminan después de las cabeceras y se verifica
 *             que no queden cabeceras de otros servicios apuntando a ellos.
 *
 *             No se elimina SSI_ANEXO (catálogo) ni otras dependencias.
 *
 *             ADVERTENCIA: SSI_ANEXO_CABECERA_AUDIO referencia
 *             ID_ANEXO_CABECERA sin FK física; sus registros quedarán
 *             huérfanos. Se reporta aquí, pero NO se incluye en el DELETE
 *             (alcance restringido a 2 tablas).
 *
 * Autor     : OpenCode
 * Fecha     : 2026-08-12
 * ===================================================================== */

-- =============================================================
-- 0. VALIDACIÓN PREVIA (solo lectura, sin DML)
-- =============================================================

-- 0.1 Conteo de anexos SSI_ANEXO con ID_SERVICIO_PADRE = 5
SELECT COUNT(*) AS CANT_ANEXOS_EDUCALLE
FROM SSI_ANEXO a
WHERE a.ID_SERVICIO_PADRE = 5
/

-- 0.2 Conteo de cabeceras SSI_ANEXOS_CABECERA (ID_SERVICIO_PADRE = 5)
SELECT COUNT(*) AS CANT_CABECERAS_EDUCALLE
FROM SSI_ANEXOS_CABECERA ac
WHERE EXISTS (
   SELECT 1
   FROM SSI_ANEXO a
   WHERE a.ID_ANEXO = ac.ID_ANEXO
     AND a.ID_SERVICIO_PADRE = 5
)
/

-- 0.3 Conteo de respuestas SSI_ANEXOS_RESPUESTAS_V2 (ID_SERVICIO_PADRE = 5)
SELECT COUNT(*) AS CANT_RESPUESTAS_EDUCALLE
FROM SSI_ANEXOS_RESPUESTAS_V2 rv
WHERE EXISTS (
   SELECT 1
   FROM SSI_ANEXO a
   WHERE a.ID_ANEXO = rv.ID_ANEXO
     AND a.ID_SERVICIO_PADRE = 5
)
/

-- 0.4 (ADVERTENCIA / opcional) Huérfanos potenciales en SSI_ANEXO_CABECERA_AUDIO
--     No se eliminan; solo se informa cuántos quedarían sin cabecera.
SELECT COUNT(*) AS CANT_AUDIO_HUERFANOS
FROM SSI_ANEXO_CABECERA_AUDIO au
WHERE EXISTS (
   SELECT 1
   FROM SSI_ANEXOS_CABECERA ac
   JOIN SSI_ANEXO a ON a.ID_ANEXO = ac.ID_ANEXO
   WHERE ac.ID_ANEXO_CABECERA = au.ID_ANEXO_CABECERA
     AND a.ID_SERVICIO_PADRE = 5
)
/

-- 0.5 Conteo de espacios de intervención SSI_ESP_INTERVENCION (ID_SERVICIO_PADRE = 5)
SELECT
  -- COUNT(*) AS CANT_ESP_INTERVENCION_EDUCALLE
  ei.*
FROM SSI_ESP_INTERVENCION ei
WHERE ei.ID_SERVICIO_PADRE = 5
ORDER BY ei.ID_ESP_INTERV DESC
/

-- 0.6 Cabeceras de OTROS servicios que apuntan a espacios EDUCALLE
--     (deben ser 0; si no, el DELETE 1.3 dejaría referencias huérfanas)
SELECT COUNT(*) AS CANT_CABECERAS_AJENAS_A_ESP_EDUCALLE
FROM SSI_ANEXOS_CABECERA ac
WHERE ac.ID_ESP_INTERV IN (
   SELECT ei.ID_ESP_INTERV
   FROM SSI_ESP_INTERVENCION ei
   WHERE ei.ID_SERVICIO_PADRE = 5
)
  AND NOT EXISTS (
   SELECT 1
   FROM SSI_ANEXO a
   WHERE a.ID_ANEXO = ac.ID_ANEXO
     AND a.ID_SERVICIO_PADRE = 5
)
/


-- =============================================================
-- 1. DELETE FÍSICO (hijo primero, luego padre)
-- =============================================================

-- 1.1 Respuestas (hijo) SSI_ANEXOS_RESPUESTAS_V2
DELETE FROM SSI_ANEXOS_RESPUESTAS_V2 rv
WHERE EXISTS (
   SELECT 1
   FROM SSI_ANEXO a
   WHERE a.ID_ANEXO = rv.ID_ANEXO
     AND a.ID_SERVICIO_PADRE = 5
)
/

-- ! COMMIT;

-- 1.2 Cabeceras (padre) SSI_ANEXOS_CABECERA
DELETE FROM SSI_ANEXOS_CABECERA ac
WHERE EXISTS (
   SELECT 1
   FROM SSI_ANEXO a
   WHERE a.ID_ANEXO = ac.ID_ANEXO
     AND a.ID_SERVICIO_PADRE = 5
)
/

-- ! COMMIT;
-- ? ROLLBACK;

-- 1.3 Espacios de intervención (padre de SSI_ANEXOS_CABECERA.ID_ESP_INTERV)
DELETE FROM SSI_ESP_INTERVENCION ei
WHERE
  -- ei.ID_SERVICIO_PADRE = 5
  ei.ID_ESP_INTERV = 207
/

-- ! COMMIT;
-- ? ROLLBACK;


-- =============================================================
-- 2. VERIFICACIÓN POSTERIOR (se espera 0 en cada conteo)
-- =============================================================

-- 2.1 Cabeceras SSI_ANEXOS_CABECERA (debe ser 0)
SELECT COUNT(*) AS CANT_CABECERAS_RESTANTES
FROM SSI_ANEXOS_CABECERA ac
WHERE EXISTS (
   SELECT 1
   FROM SSI_ANEXO a
   WHERE a.ID_ANEXO = ac.ID_ANEXO
     AND a.ID_SERVICIO_PADRE = 5
)
/

-- 2.2 Respuestas SSI_ANEXOS_RESPUESTAS_V2 (debe ser 0)
SELECT COUNT(*) AS CANT_RESPUESTAS_RESTANTES
FROM SSI_ANEXOS_RESPUESTAS_V2 rv
WHERE EXISTS (
   SELECT 1
   FROM SSI_ANEXO a
   WHERE a.ID_ANEXO = rv.ID_ANEXO
     AND a.ID_SERVICIO_PADRE = 5
)
/

-- 2.3 Espacios de intervención SSI_ESP_INTERVENCION (debe ser 0)
SELECT COUNT(*) AS CANT_ESP_INTERVENCION_RESTANTES
FROM SSI_ESP_INTERVENCION ei
WHERE ei.ID_SERVICIO_PADRE = 5
/
