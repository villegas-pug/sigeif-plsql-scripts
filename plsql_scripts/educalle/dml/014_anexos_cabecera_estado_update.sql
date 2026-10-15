-- =============================================================
-- Archivo   : dml/014_anexos_cabecera_estado_update.sql
-- Propósito : UPDATE de ESTADO = 3 en SSI_ANEXOS_CABECERA para 64 cabeceras de anexo con fecha de inscripción.
-- Tabla     : SSI_ANEXOS_CABECERA
-- Condiciones:
--   - FECHA_INSCRIPCION IS NOT NULL
--   - ID_ANEXO_CABECERA IN (64 IDs literales, rango 517 a 585 sin 577-580 ni 582)
--   - SSI_ANEXO.ID_SERVICIO_PADRE = 5 (anexo vinculado por ID_ANEXO)
-- Notas     : No modifica USU_MODIFICA ni FECHA_MODIFICA.
--             El UPDATE usa EXISTS (Oracle no admite UPDATE...JOIN); los SELECT usan JOIN.
--             COMMIT/ROLLBACK comentados: ejecutar manualmente tras revisar la postvalidación.
-- =============================================================

-- -------------------------------------------------------------
-- 1. PREVALIDACIÓN (solo lectura): estado actual de los 64 IDs
--    Filas con INSCRIPCION = 'NULA' no serán afectadas por el UPDATE.
-- -------------------------------------------------------------
SELECT c.ESTADO AS estado_actual,
       CASE WHEN c.FECHA_INSCRIPCION IS NULL THEN 'NULA' ELSE 'NO_NULA' END AS inscripcion,
       COUNT(*) AS total_filas
FROM SSI_ANEXOS_CABECERA c
JOIN SSI_ANEXO an ON c.ID_ANEXO = an.ID_ANEXO
WHERE
   /* c.ID_ANEXO_CABECERA IN (
      585, 584, 583, 581, 576, 575, 574, 573, 572, 571, 570, 569, 568, 567, 566, 565,
      564, 563, 562, 561, 560, 559, 558, 557, 556, 555, 554, 553, 552, 551, 550, 549,
      548, 547, 546, 545, 544, 543, 542, 541, 540, 539, 538, 537, 536, 535, 534, 533,
      532, 531, 530, 529, 528, 527, 526, 525, 524, 523, 522, 521, 520, 519, 518, 517
   ) */
   c.ESTADO = 1
   AND c.FECHA_INSCRIPCION IS NOT NULL
   AND an.ID_SERVICIO_PADRE = 5
GROUP BY
   c.ESTADO,
   CASE WHEN c.FECHA_INSCRIPCION IS NULL THEN 'NULA' ELSE 'NO_NULA' END
ORDER BY
   c.ESTADO,
   inscripcion
/

-- -------------------------------------------------------------
-- 2. UPDATE
-- -------------------------------------------------------------
UPDATE SSI_ANEXOS_CABECERA c
   SET c.ESTADO = 2
WHERE
   /* c.ESTADO = 1
   AND c.FECHA_INSCRIPCION IS NOT NULL
   AND EXISTS (
      SELECT 1
      FROM SSI_ANEXO an
      WHERE an.ID_ANEXO = c.ID_ANEXO
         AND an.ID_SERVICIO_PADRE = 5
   ) */
   /* AND c.ID_ANEXO_CABECERA IN (
      585, 584, 583, 581, 576, 575, 574, 573, 572, 571, 570, 569, 568, 567, 566, 565,
      564, 563, 562, 561, 560, 559, 558, 557, 556, 555, 554, 553, 552, 551, 550, 549,
      548, 547, 546, 545, 544, 543, 542, 541, 540, 539, 538, 537, 536, 535, 534, 533,
      532, 531, 530, 529, 528, 527, 526, 525, 524, 523, 522, 521, 520, 519, 518, 517
   ) */
   c.ID_ANEXO_CABECERA = 585
/

-- ! COMMIT;
-- ? ROLLBACK;

-- -------------------------------------------------------------
-- 3. POSTVALIDACIÓN (solo lectura): conteo por ESTADO sobre los mismos IDs
-- -------------------------------------------------------------
SELECT c.ESTADO AS estado_final,
       COUNT(*) AS total_filas
FROM
   SSI_ANEXOS_CABECERA c
JOIN SSI_ANEXO an ON c.ID_ANEXO = an.ID_ANEXO
WHERE
   c.ID_ANEXO_CABECERA IN (
      585, 584, 583, 581, 576, 575, 574, 573, 572, 571, 570, 569, 568, 567, 566, 565,
      564, 563, 562, 561, 560, 559, 558, 557, 556, 555, 554, 553, 552, 551, 550, 549,
      548, 547, 546, 545, 544, 543, 542, 541, 540, 539, 538, 537, 536, 535, 534, 533,
      532, 531, 530, 529, 528, 527, 526, 525, 524, 523, 522, 521, 520, 519, 518, 517
   )
   AND an.ID_SERVICIO_PADRE = 5
GROUP BY
   c.ESTADO
ORDER BY
   c.ESTADO
/

-- COMMIT;
-- ROLLBACK;


SELECT COUNT(1) FROM SSI_ANEXOS_CABECERA c
JOIN SSI_ANEXO a ON c.ID_ANEXO = a.ID_ANEXO
WHERE
   a.ID_SERVICIO_PADRE = 5
/



SELECT * FROM SSI_ANEXO
/

SELECT * FROM SSI_ANEXO
/

SELECT * FROM SSI_ESP_INTERVENCION i
WHERE
   -- i.ESP_UBIGEO = '090000'
   i.ID_ESP_INTERV = 52
/

SELECT 
   c.*
FROM SSI_ANEXOS_CABECERA c
JOIN SSI_ANEXO an ON c.ID_ANEXO = an.ID_ANEXO
WHERE
   an.ID_SERVICIO_PADRE = 5
ORDER BY
   c.ID_ANEXO_CABECERA DESC
/