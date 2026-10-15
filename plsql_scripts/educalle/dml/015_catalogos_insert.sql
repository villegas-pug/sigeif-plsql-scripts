-- =============================================================
-- Archivo   : dml/015_catalogos_insert.sql
-- Propósito : Plantilla de INSERT de catálogos de EDUCALLE sobre TGCATALOGO.
--             Sin valores definidos aún: las secciones de INSERT están
--             comentadas y deben completarse antes de ejecutar.
-- Requiere  : Tabla TGCATALOGO existente (CATGRUPO/CATSUBGRUPO NUMBER(3),
--             CATTIPO NUMBER(8), CATDESCRIPCION VARCHAR2(500)).
-- Notas     : - Referencia de estructura: dml_ssi_inabif_v1.sql (secciones 2 a 4 y 22).
--             - El catálogo no documenta una secuencia para TGCATALOGO:
--               IDCATALOGO se asigna manualmente a partir de la prevalidación (sección 1).
--             - Columnas NOT NULL: IDCATALOGO, CATGRUPO, CATSUBGRUPO, CATTIPO,
--               CATDESCRIPCION, CATESTADO, CATUSUREGISTRA, CATFECREGISTRA.
--             - COMMIT y ROLLBACK permanecen comentados: activarlos solo tras validar.
-- Autor     : [ REEMPLAZAR: nombre del autor ]
-- Fecha     : [ REEMPLAZAR: fecha de creación ]
-- =============================================================


/*
*  ░ 1. Prevalidación (SELECT de solo lectura)
* ============================================================================================================================================= */

-- 1.1 Siguiente IDCATALOGO libre (MAX + 1). Usar como primer IDCATALOGO de la sección 3.
--     Advertencia: MAX + 1 no es seguro ante inserciones concurrentes; revisar justo antes de ejecutar.
SELECT
   NVL(MAX(cat.IDCATALOGO), 0) + 1 AS SIGUIENTE_IDCATALOGO
FROM TGCATALOGO cat
/

-- 1.2 Existencia previa del grupo/subgrupo (debe devolver 0 filas si el grupo es nuevo).
--     Binds: :p_catgrupo, :p_catsubgrupo
SELECT
   cat.IDCATALOGO,
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO,
   cat.CATDESCRIPCION,
   cat.CATESTADO
FROM TGCATALOGO cat
WHERE cat.CATGRUPO    = :p_catgrupo
  AND cat.CATSUBGRUPO = :p_catsubgrupo
ORDER BY
   cat.CATTIPO
/

-- 1.3 Conteo de filas existentes por grupo (todos los subgrupos). Bind: :p_catgrupo
SELECT
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   COUNT(*) AS TOTAL_FILAS
FROM TGCATALOGO cat
-- WHERE cat.CATGRUPO = :p_catgrupo
GROUP BY
   cat.CATGRUPO,
   cat.CATSUBGRUPO
ORDER BY
   cat.CATSUBGRUPO
/

-- 1.4
SELECT 
   c.*
FROM TGCATALOGO c
ORDER BY
    c.CATGRUPO DESC
/

-- ! COMMIT;
-- ====================================================================================================== */


/*
*  ░ 2. Identificar los últimos grupos de `TGCATALOGO` (SELECT de solo lectura)
* ============================================================================================================================================= */

-- Nota: CATGRUPO es NUMBER(3), por lo que el valor máximo permitido es 999.
-- Advertencia: ambas consultas recorren TGCATALOGO completa (probable full table scan); es aceptable para un catálogo pequeño.

-- 2.1 Últimos 10 grupos con su MAX(CATSUBGRUPO), MAX(IDCATALOGO) y cantidad de filas.
--     Se ordena en la subconsulta y se limita con ROWNUM en la consulta externa.
SELECT
   ult.CATGRUPO,
   ult.MAX_CATSUBGRUPO,
   ult.MAX_IDCATALOGO,
   ult.TOTAL_FILAS
FROM (
   SELECT
      cat.CATGRUPO,
      MAX(cat.CATSUBGRUPO) AS MAX_CATSUBGRUPO,
      MAX(cat.IDCATALOGO)  AS MAX_IDCATALOGO,
      COUNT(1)             AS TOTAL_FILAS
   FROM TGCATALOGO cat
   GROUP BY
      cat.CATGRUPO
   ORDER BY
      cat.CATGRUPO DESC
) ult
WHERE ROWNUM <= 10
/

-- 2.2 Detalle del grupo más alto (CATGRUPO = MAX).
SELECT
   cat.IDCATALOGO,
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO,
   cat.CATDESCRIPCION,
   cat.CATESTADO
FROM TGCATALOGO cat
WHERE cat.CATGRUPO = (
   SELECT MAX(gru.CATGRUPO)
   FROM TGCATALOGO gru
)
ORDER BY
   cat.CATSUBGRUPO,
   cat.CATTIPO
/
-- ====================================================================================================== */


/*
*  ░ 3. [EJEMPLO COMENTADO] Crear grupo: "<NOMBRE DEL GRUPO>" → `TGCATALOGO`
* ============================================================================================================================================= */

-- Convención de la fila cabecera/subgrupo/tipo (según dml_ssi_inabif_v1.sql):
/*
   CATGRUPO = <por definir>; CATSUBGRUPO = <por definir>; CATTIPO = <por definir>;                  */

-- <CATGRUPO>, <CATSUBGRUPO>, <CATTIPO>
-- Reemplazar los placeholders y quitar el comentario externo para habilitar el INSERT.
-- Ejemplo (valores ilustrativos, NO válidos):

INSERT INTO TGCATALOGO(
               IDCATALOGO,
               CATGRUPO,
               CATSUBGRUPO,
               CATTIPO,
               CATDESCRIPCION,
               CATESTADO,
               CATUSUREGISTRA,
               CATFECREGISTRA
)
   SELECT NULL, 120, 0, 0, 'EDUCADORES DE CALLE - EDUCALLE', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 120, 1, 1, 'SEDE CENTRAL', 1, 1, SYSDATE FROM DUAL
/


-- ! COMMIT;
-- ? ROLLBACK;
-- ====================================================================================================== */


/*
*  ░ 4. Postvalidación (SELECT de solo lectura)
* ============================================================================================================================================= */

-- 4.1 Verificar las filas insertadas por grupo. Bind: :p_catgrupo
SELECT
   cat.IDCATALOGO,
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO,
   cat.CATDESCRIPCION,
   cat.CATESTADO,
   cat.CATUSUREGISTRA,
   cat.CATFECREGISTRA
FROM TGCATALOGO cat
WHERE cat.CATGRUPO = :p_catgrupo
ORDER BY
   cat.CATSUBGRUPO,
   cat.CATTIPO
/

-- 4.2 Detectar IDCATALOGO duplicados (debe devolver 0 filas).
SELECT
   cat.IDCATALOGO,
   COUNT(*) AS TOTAL_REPETIDOS
FROM TGCATALOGO cat
GROUP BY
   cat.IDCATALOGO
HAVING COUNT(*) > 1
/

-- 4.3 Detectar combinaciones CATGRUPO/CATSUBGRUPO/CATTIPO repetidas dentro del grupo. Bind: :p_catgrupo
SELECT
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO,
   COUNT(*) AS TOTAL_REPETIDOS
FROM TGCATALOGO cat
WHERE cat.CATGRUPO = :p_catgrupo
GROUP BY
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO
HAVING COUNT(*) > 1
/
-- ====================================================================================================== */
