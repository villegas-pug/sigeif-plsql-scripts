/* Delete: respuestas de anexos por servicio, numero de anexo y codigo de familia */

-- =============================================================
-- Elimina de SSI_ANEXOS_RESPUESTAS las respuestas de un anexo
-- para una familia identificada por su codigo (SSI_CODIGOS_FAMILIAS).
-- Binds:
--   :p_id_servicio  -> SI_ID_SERVICIO (ej. 2 = PUNCHE)
--   :p_num_anexo    -> SSI_ANEXOS_PREGUNTAS.AP_NUM_ANEXO
--   :p_cod_familia  -> SSI_CODIGOS_FAMILIAS.CF_CODIGO
-- ADVERTENCIA: borrado fisico irreversible. Ejecutar antes el COUNT.
-- =============================================================

-- 0. Prevalidacion (cantidad de filas a eliminar)
SELECT 
	-- COUNT(1) AS total_respuestas
	ar.*
FROM SSI_ANEXOS_RESPUESTAS ar
WHERE 
	/* EXISTS (
		SELECT 1
		FROM SSI_CODIGOS_FAMILIAS cf
		WHERE cf.PF_ID_FAMILIA = ar.PF_ID_FAMILIA
		/* AND cf.CF_CODIGO IN (
				'130102-4-0299'
			)
		AND cf.SI_ID_SERVICIO = 2 -- * PUNCHE
) */
EXISTS (
   SELECT 1
   FROM SSI_ANEXOS_PREGUNTAS ap
   WHERE ap.AP_ID_PREGUNTA = ar.AP_ID_PREGUNTA
     AND ap.SI_ID_SERVICIO = 2 -- * PUNCHE
     -- AND ap.AP_NUM_ANEXO = 25 -- :p_num_anexo
     AND ap.AP_NUM_ANEXO = 6 -- :p_num_anexo
)
/

-- 1. Respuestas de anexos
DELETE FROM SSI_ANEXOS_RESPUESTAS ar
WHERE EXISTS (
   SELECT 1
   FROM SSI_CODIGOS_FAMILIAS cf
   WHERE 
    	cf.PF_ID_FAMILIA = ar.PF_ID_FAMILIA
     	AND cf.CF_CODIGO IN (
			'130102-4-0299',
			'130102-4-0300',
			'130102-4-0301',
			'130102-4-0302',
			'130102-4-0305',
			'130102-4-0306',
			'130102-4-0307',
			'130102-4-0308',
			'130102-4-0309',
			'130102-4-0310',
			'130102-4-0311',
			'130102-4-0312',
			'130102-4-0313',
			'130102-4-0314',
			'130102-4-0315',
			'130102-4-0316',
			'130102-4-0317',
			'130102-4-0318',
			'130102-4-0319',
			'130102-4-0321',
			'130102-4-0322',
			'130102-4-0323',
			'130102-4-0324',
			'130102-4-0325',
			'130102-4-0327',
			'130102-4-0328',
			'130102-4-0330'
		)
     	AND cf.SI_ID_SERVICIO = 2 -- * PUNCHE
)
AND EXISTS (
   SELECT 1
   FROM SSI_ANEXOS_PREGUNTAS ap
   WHERE ap.AP_ID_PREGUNTA = ar.AP_ID_PREGUNTA
     AND ap.SI_ID_SERVICIO = 2 -- * PUNCHE
     AND ap.AP_NUM_ANEXO = 25 -- :p_num_anexo
)
/

-- ! COMMIT;
-- ? ROLLBACK;


/*

(
    '130102-4-0299',
    '130102-4-0300',
    '130102-4-0301',
    '130102-4-0302',
    '130102-4-0305',
    '130102-4-0306',
    '130102-4-0307',
    '130102-4-0308',
    '130102-4-0309',
    '130102-4-0310',
    '130102-4-0311',
    '130102-4-0312',
    '130102-4-0313',
    '130102-4-0314',
    '130102-4-0315',
    '130102-4-0316',
    '130102-4-0317',
    '130102-4-0318',
    '130102-4-0319',
    '130102-4-0321',
    '130102-4-0322',
    '130102-4-0323',
    '130102-4-0324',
    '130102-4-0325',
    '130102-4-0327',
    '130102-4-0328',
    '130102-4-0330'
)


*/