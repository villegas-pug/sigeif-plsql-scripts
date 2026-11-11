-- =============================================================
-- Archivo   : dml/014_catalogos_parentesco_insert.sql
-- Propósito : Insertar en TGCATALOGO el grupo de catálogo PARENTESCO
--             de PUNCHE con sus 11 tipos de parentesco:
--             ESPOSO/A, HIJO/HIJA, HIJASTRO/A, NIETO/A, CONVIVIENTE,
--             PADRE/MADRE, HERMANO/A, TÍO/A, SOBRINO/A,
--             OTRO(A) PARIENTE, OTRO(A) NO PARIENTE.
-- Incluye   : subgrupo CUIDADOR (CATSUBGRUPO = 2) con el tipo
--             'Mismo cuidador principal', dentro del mismo grupo 121.
-- Requiere  : Tabla TGCATALOGO existente (CATGRUPO/CATSUBGRUPO NUMBER(3),
--             CATTIPO NUMBER(8), CATDESCRIPCION VARCHAR2(500)).
-- Guía      : educalle/dml/015_catalogos_insert.sql (estructura de secciones).
-- Notas     : - Patrón cabecera/subgrupo/tipos: dml_ssi_inabif_v1.sql (sección 21).
--             - IDCATALOGO se inserta como NULL (decisión del solicitante).
--               No hay secuencia ni default documentados en el catálogo: si el
--               INSERT falla por NOT NULL (ORA-01400), asignar IDs manuales
--               a partir de la prevalidación (MAX + 1).
--             - Marcador <CATGRUPO>: reemplazar por el grupo libre obtenido en
--               la sección 2.1 antes de ejecutar la sección 3.
--             - Columnas NOT NULL: IDCATALOGO, CATGRUPO, CATSUBGRUPO, CATTIPO,
--               CATDESCRIPCION, CATESTADO, CATUSUREGISTRA, CATFECREGISTRA.
--             - COMMIT y ROLLBACK permanecen comentados: activarlos solo tras validar.
-- Autor     : [ REEMPLAZAR: nombre del autor ]
-- Fecha     : 2026-11-02
-- =============================================================


/*
*  ░ 1. Prevalidación (SELECT de solo lectura)
* ============================================================================================================================================= */

-- 1.1 Existencia previa del grupo/subgrupo a crear (debe devolver 0 filas).
--     Binds: :p_catgrupo (ver 2.1 para el grupo libre), :p_catsubgrupo (= 1)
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

-- 1.2 Descripciones de parentesco ya existentes en TGCATALOGO (informativo).
--     Si aparecen filas, revisar si ya existe un grupo de parentesco antes de insertar.
SELECT
   cat.IDCATALOGO,
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO,
   cat.CATDESCRIPCION
FROM TGCATALOGO cat
WHERE UPPER(cat.CATDESCRIPCION) IN (
   'ESPOSO/A',
   'HIJO/HIJA',
   'HIJASTRO/A',
   'NIETO/A',
   'CONVIVIENTE',
   'PADRE/MADRE',
   'HERMANO/A',
   'TÍO/A',
   'SOBRINO/A',
   'OTRO(A) PARIENTE',
   'OTRO(A) NO PARIENTE'
)
ORDER BY
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO
/

-- ====================================================================================================== */


/*
*  ░ 2. Identificar los últimos grupos de `TGCATALOGO` (SELECT de solo lectura)
* ============================================================================================================================================= */

-- Nota: CATGRUPO es NUMBER(3), por lo que el valor máximo permitido es 999.
-- Advertencia: ambas consultas recorren TGCATALOGO completa (probable full table scan); es aceptable para un catálogo pequeño.

-- 2.1 Últimos 10 grupos con su MAX(CATSUBGRUPO), MAX(IDCATALOGO) y cantidad de filas.
--     Se ordena en la subconsulta y se limita con ROWNUM en la consulta externa.
--     Tomar como <CATGRUPO> el siguiente valor libre (MAX(CATGRUPO) + 1).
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
*  ░ 3. Crear grupo "PARENTESCO" (cabecera + subgrupo + 11 tipos) → `TGCATALOGO`
* ============================================================================================================================================= */

-- Convención de la fila cabecera/subgrupo/tipo (según dml_ssi_inabif_v1.sql, sección 21):
--   CATSUBGRUPO = 0, CATTIPO = 0 → cabecera del grupo
--   CATSUBGRUPO = 1, CATTIPO = 0 → subgrupo PARENTESCO
--   CATSUBGRUPO = 1, CATTIPO = 1..11 → tipos de parentesco
-- Reemplazar <CATGRUPO> por el valor obtenido en 2.1 antes de ejecutar.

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
   SELECT NULL, 121, 0, 0, 'FAMILIAS IGUALITARIAS(NNA)', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 0, 'PARENTESCO', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 1, 'ESPOSO/A', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 2, 'HIJO/HIJA', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 3, 'HIJASTRO/A', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 4, 'NIETO/A', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 5, 'CONVIVIENTE', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 6, 'PADRE/MADRE', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 7, 'HERMANO/A', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 8, 'TÍO/A', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 9, 'SOBRINO/A', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 10, 'OTRO(A) PARIENTE', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 1, 11, 'OTRO(A) NO PARIENTE', 1, 1, SYSDATE FROM DUAL
/

-- ! COMMIT;
-- ? ROLLBACK;
-- ====================================================================================================== */


/*
*  ░ 4. Crear subgrupo "CUIDADOR" (cabecera + 1 tipo) → `TGCATALOGO`
* ============================================================================================================================================= */

-- Convención: CATSUBGRUPO = 2, CATTIPO = 0 → subgrupo CUIDADOR
--             CATSUBGRUPO = 2, CATTIPO = 1 → tipo "Mismo cuidador principal"
-- Mismo grupo 121 que PARENTESCO. IDCATALOGO se inserta como NULL (igual que en la sección 3).

-- 4.1 Prevalidación (SELECT de solo lectura): debe devolver 0 filas.
SELECT
   cat.IDCATALOGO,
   cat.CATGRUPO,
   cat.CATSUBGRUPO,
   cat.CATTIPO,
   cat.CATDESCRIPCION,
   cat.CATESTADO
FROM TGCATALOGO cat
WHERE cat.CATGRUPO    = 121
  AND cat.CATSUBGRUPO = 2
ORDER BY
   cat.CATTIPO
/

-- 4.2 Insertar subgrupo CUIDADOR y su tipo.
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
   SELECT NULL, 121, 2, 0, 'PARENTESCO CUIDADOR', 1, 1, SYSDATE FROM DUAL
   UNION ALL
   SELECT NULL, 121, 2, 1, 'Mismo cuidador principal', 1, 1, SYSDATE FROM DUAL
/

-- ! COMMIT;
-- ? ROLLBACK;
-- ====================================================================================================== */


/*
*  ░ 5. Postvalidación (SELECT de solo lectura)
* ============================================================================================================================================= */

-- 5.1 Verificar las filas insertadas del grupo 121 (PARENTESCO + CUIDADOR).
--     Esperado: 15 filas.
--     - PARENTESCO (13): 1 cabecera CATSUBGRUPO = 0, 1 subgrupo CATSUBGRUPO = 1
--       con CATTIPO = 0 y 11 tipos CATTIPO = 1..11.
--     - CUIDADOR (2): 1 subgrupo CATSUBGRUPO = 2 con CATTIPO = 0 y 1 tipo CATTIPO = 1.
--     Bind: :p_catgrupo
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
WHERE cat.CATGRUPO = 121
ORDER BY
   cat.CATSUBGRUPO,
   cat.CATTIPO
/

-- 5.2 Detectar IDCATALOGO duplicados o NULL (debe devolver 0 filas).
SELECT
   cat.IDCATALOGO,
   COUNT(*) AS TOTAL_REPETIDOS
FROM TGCATALOGO cat
WHERE cat.IDCATALOGO IS NULL
   OR cat.IDCATALOGO IN (
      SELECT dup.IDCATALOGO
      FROM TGCATALOGO dup
      GROUP BY dup.IDCATALOGO
      HAVING COUNT(*) > 1
   )
GROUP BY
   cat.IDCATALOGO
/

-- 5.3 Detectar combinaciones CATGRUPO/CATSUBGRUPO/CATTIPO repetidas dentro del grupo (debe devolver 0 filas). Bind: :p_catgrupo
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
