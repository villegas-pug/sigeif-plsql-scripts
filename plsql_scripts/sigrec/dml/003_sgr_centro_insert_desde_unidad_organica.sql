-- =============================================================
-- Archivo   : sigrec/dml/003_sgr_centro_insert_desde_unidad_organica.sql
-- Propósito : Dar de alta en SGR_CENTRO los centros derivados de las
--             unidades orgánicas de TGUNIDADORGANICA cuya unidad padre
--             es 73 (UOR_UNIDAD_PADRE = 73).
-- Origen    : TGUNIDADORGANICA uo
-- Destino   : SGR_CENTRO c
-- Filtro    : uo.UOR_UNIDAD_PADRE = 73 (literal de negocio, sin bind)
-- Mapeo     : SGR_CENTRO.ID_UNIDAD_ORGANICA <- uo.IDUNIDADORGANICA
--             SGR_CENTRO.NOMBRE             <- uo.UORNOMBRE
--             SGR_CENTRO.CODIGO             <- uo.UOR_CODIGO_CENTRO
--             SGR_CENTRO.DIRECCION          <- uo.UORDIRECCION
--             SGR_CENTRO.CONDICION_INMUEBLE <- 'PROPIO' (literal)
--             SGR_CENTRO.ESTADO             <- 1 (literal)
--             SGR_CENTRO.ELIMINADO          <- 0 (literal)
--             SGR_CENTRO.FEC_REGISTRA       <- SYSTIMESTAMP
--             SGR_CENTRO.USU_REGISTRA       <- 1 (literal)
--             No se insertan: ID (identity por defecto del catálogo) ni el
--             resto de columnas, que quedan NULL o con su valor por defecto.
-- Requiere  : Tablas SGR_CENTRO y TGUNIDADORGANICA confirmadas en el catálogo.
-- Idempotencia: NOT EXISTS sobre c.ID_UNIDAD_ORGANICA; re-ejecutar no
--             duplica unidades ya dadas de alta.
-- Supuestos :
--             - Sin truncar: si un valor excede la longitud destino, la
--               prevalidación lo reporta y el INSERT no debe ejecutarse.
--             - Se valida también LENGTHB además de LENGTH, porque el catálogo
--               no indica si las longitudes VARCHAR2 son BYTE o CHAR.
-- Riesgos abiertos (pendientes de decisión, no resueltos en el script):
--             - CODIGO (VARCHAR2 3): el catálogo no documenta UNIQUE ni índices
--               para SGR_CENTRO. La prevalidación solo valida longitud y nulidad;
--               no detecta códigos duplicados entre orígenes ni contra filas
--               existentes de SGR_CENTRO.
--             - UORESTADO y UORELIMINADO del origen no se filtran. Decisión
--               pendiente del solicitante.
--             - FK de ID_UNIDAD_ORGANICA no confirmada en el catálogo.
--             - NOT EXISTS también considera las filas de SGR_CENTRO con
--               ELIMINADO = 1: una unidad con baja lógica no se reinserta.
-- Ejecución : 1) Ejecutar la sección 1 (prevalidación).
--             2) Si la sección 1 devuelve filas, NO ejecutar la sección 3.
--             3) Verificar conteos de las secciones 2 y 4.
--             4) COMMIT comentado: activarlo solo con autorización explícita.
-- Autor     : [ REEMPLAZAR: nombre del autor ]
-- Fecha     : 2026-11-24
-- =============================================================


-- =============================================================
-- 1. Prevalidación (SELECT de solo lectura)
-- =============================================================

-- 1.1 Filas de origen que violan longitud o nulidad de las columnas destino.
--     Debe devolver 0 filas. Si devuelve filas, NO ejecutar la sección 3.
--     Límites destino: CODIGO VARCHAR2(3) NOT NULL, NOMBRE VARCHAR2(180) NOT NULL,
--     DIRECCION VARCHAR2(250).
SELECT
   uo.IDUNIDADORGANICA,
   uo.UOR_CODIGO_CENTRO,
   LENGTH(uo.UOR_CODIGO_CENTRO)  AS len_codigo,
   LENGTHB(uo.UOR_CODIGO_CENTRO) AS lenb_codigo,
   uo.UORNOMBRE,
   LENGTH(uo.UORNOMBRE)          AS len_nombre,
   LENGTHB(uo.UORNOMBRE)         AS lenb_nombre,
   LENGTH(uo.UORDIRECCION)       AS len_direccion,
   LENGTHB(uo.UORDIRECCION)      AS lenb_direccion
FROM TGUNIDADORGANICA uo
WHERE uo.UOR_UNIDAD_PADRE = 73
AND (
      uo.UOR_CODIGO_CENTRO IS NULL
   OR LENGTH(uo.UOR_CODIGO_CENTRO)  > 3
   OR LENGTHB(uo.UOR_CODIGO_CENTRO) > 3
   OR uo.UORNOMBRE IS NULL
   OR LENGTH(uo.UORNOMBRE)          > 180
   OR LENGTHB(uo.UORNOMBRE)         > 180
   OR LENGTH(uo.UORDIRECCION)       > 250
   OR LENGTHB(uo.UORDIRECCION)      > 250
)
/


-- =============================================================
-- 2. Conteo previo
-- =============================================================

-- 2.1 Unidades de origen con el filtro y cuántas quedan pendientes de insertar.
SELECT
   COUNT(*) AS total_origen,
   NVL(SUM(CASE
             WHEN NOT EXISTS (
                SELECT 1
                FROM SGR_CENTRO c
                WHERE c.ID_UNIDAD_ORGANICA = uo.IDUNIDADORGANICA
             ) THEN 1
             ELSE 0
          END), 0) AS pendientes_insertar
FROM TGUNIDADORGANICA uo
WHERE uo.UOR_UNIDAD_PADRE = 73
/


-- =============================================================
-- 3. INSERT idempotente
-- =============================================================

INSERT INTO SGR_CENTRO (
   ID_UNIDAD_ORGANICA,
   NOMBRE,
   CODIGO,
   DIRECCION,
   CONDICION_INMUEBLE,
   ESTADO,
   ELIMINADO,
   FEC_REGISTRA,
   FEC_ACTUALIZA,
   USU_REGISTRA,
   USU_ACTUALIZA
)
SELECT
   uo.IDUNIDADORGANICA,
   uo.UORNOMBRE,
   uo.IDUNIDADORGANICA,
   uo.UORDIRECCION,
   'PROPIO',
   1,
   0,
   SYSTIMESTAMP,
   SYSTIMESTAMP,
   10,
   10
FROM TGUNIDADORGANICA uo
WHERE uo.UOR_UNIDAD_PADRE = 73
AND NOT EXISTS (
   SELECT 1
   FROM SGR_CENTRO c
   WHERE c.ID_UNIDAD_ORGANICA = uo.IDUNIDADORGANICA
)
/

-- ! COMMIT;
-- ? ROLLBACK; -- Activar solo tras validar la sección 4

SELECT * FROM SGR_CENTRO c
ORDER BY c.ID ASC
/

UPDATE SGR_CENTRO c
   SET c.CODIGO = c.ID
/

-- =============================================================
-- 4. Conteo posterior (verificación)
-- =============================================================

-- 4.1 Unidades de origen (filtro UOR_UNIDAD_PADRE = 73) que tienen centro en SGR_CENTRO.
--     Debe coincidir con total_origen de la sección 2.1.
SELECT
   COUNT(DISTINCT c.ID_UNIDAD_ORGANICA) AS unidades_con_centro
FROM SGR_CENTRO c
WHERE c.ID_UNIDAD_ORGANICA IN (
   SELECT uo.IDUNIDADORGANICA
   FROM TGUNIDADORGANICA uo
   WHERE uo.UOR_UNIDAD_PADRE = 73
)
/


-- =============================================================
-- 5. Confirmación
-- =============================================================

-- COMMIT;

SELECT * FROM SGR_CENTRO;