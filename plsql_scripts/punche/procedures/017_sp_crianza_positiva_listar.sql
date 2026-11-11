-- =============================================================
-- Tipo     : PROCEDURE
-- Nombre   : PRC_PUNCHE_CRIANZA_LISTAR
-- Proposito: Reporte del Anexo 29 "Crianza positiva" de PUNCHE (servicio 2);
--            una fila por familia, ultima respuesta por sujeto/pregunta y
--            precedencia del cuidador.
-- Grano    : UNA FILA POR FAMILIA elegible (ficha con respuestas del anexo).
-- Parametros (firma y defaults de 003/007/016):
--   p_fecha_ini IN DATE DEFAULT NULL: AR_FECHA_REGISTRA >= inicio; NULL abierto.
--   p_fecha_fin IN DATE DEFAULT NULL: AR_FECHA_REGISTRA < fin + 1; NULL abierto.
--                                     Conserva horas; para dias usar medianoche.
--   p_id_zona IN NUMBER DEFAULT -1: NULL o -1 = todas; otro valor = ZO_ID_ZONA exacto.
--   p_cursor_out OUT SYS_REFCURSOR: 34 columnas, NRO a PRACTICAS.
-- Autor    : [ REEMPLAZAR: nombre del autor ]
-- Fecha    : 2026-11-10
-- Alcance  : Solo lectura; SELECT estatico, sin DML ni SQL dinamico.
-- =============================================================
-- CONTRATO Y DECISIONES
-- * Servicio v_id_servicio = 2 y anexo v_num_anexo = 29 fijos (sin parametro).
-- * Preguntas: 4351..4371 y 4373..4378 (27). 4372 NO aparece en las capturas
--   del anexo y se excluye (supuesto; ver SUPUESTOS Y RIESGOS).
-- * Fuente de filas: SSI_ANEXOS_RESPUESTAS (ar) unido a SSI_ANEXOS_PREGUNTAS (ap).
--   Elegible: sujeto familiar (FI_ID_INTEGRANTE NULL) o cuidador no eliminado
--   (FI_CUIDADOR = 1 y NVL(FI_ELIMINADO,0) = 0). Integrante no cuidador o
--   eliminado no es respuesta elegible.
-- * Borrado logico: NVL(AP_ELIMINADO,0) = 0 y NVL(AR_ELIMINADO,0) = 0.
--   No se filtra por AN_ESTADO, SF_ID_FASE ni AR_DESTINATARIO (defaults).
-- * Familia = ar.PF_ID_FAMILIA; si falta, fi.PF_ID_FAMILIA. Ambas presentes y
--   distintas = DISCORDANTE: la familia se rechaza (misma politica que 007).
-- * Latest por familia/sujeto/pregunta: AR_FECHA_REGISTRA DESC NULLS LAST y
--   luego AR_ID_RESPUESTA DESC (solo desempate). Precedencia por familia/pregunta:
--   cuidador antes que familiar, aunque el familiar sea mas reciente o su texto
--   sea NULL. Sin fallback por texto NULL.
-- * Cuidador: 0 -> columnas de cuidador NULL; 1 -> datos del cuidador;
--   N -> familia rechazada. Pre-validacion con error -20001 si hay rechazos;
--   el OPEN excluye con NOT EXISTS. No se elige cuidador por ID.
-- * Filtro de ficha: alguna respuesta seleccionada (tras latest y precedencia)
--   cumple ambos extremos sobre AR_FECHA_REGISTRA. Extremos NULL abiertos; rango
--   invertido -> cursor vacio. Sin TRUNC de parametros ni de fecha.
-- * Zona: LEFT JOIN a SSI_ZONA_INTERVENCION del servicio 2; ausencia conserva ficha.
-- * Baremo (4373..4378): texto de AR_RESPUESTA tal cual; sin separar
--   "puntaje - nivel", sin AR_PUNTAJE, sin recalcular ni validar rangos.
-- * FECHA (4355): texto de AR_RESPUESTA tal cual, sin normalizar ni parsear.
-- * Codigo familiar: SSI_CODIGOS_FAMILIAS servicio 2, tipo 1, estado 1,
--   eliminado 0 e integrante NULL; una fila por familia con MAYOR CF_ID_CODIGO.
--   No se usa MAX textual ni fecha. Ausencia conserva NULL.
-- * Vacio Oracle = NULL. Sin TRIM en respuestas de pregunta.
--
-- CATALOGO (leido en esta sesion; nombres y tipos verificados)
-- * SSI_ANEXOS_PREGUNTAS: AP_ID_PREGUNTA NUMBER NOT NULL; SI_ID_SERVICIO NUMBER
--   NOT NULL; AP_NUM_ANEXO NUMBER NOT NULL; AP_ELIMINADO NUMBER(1) NULL def 0.
-- * SSI_ANEXOS_RESPUESTAS: AR_ID_RESPUESTA NUMBER NOT NULL; PF_ID_FAMILIA NUMBER
--   NULL; FI_ID_INTEGRANTE NUMBER NULL; AP_ID_PREGUNTA NUMBER NOT NULL;
--   AR_RESPUESTA VARCHAR2(4000) NULL; AR_FECHA_REGISTRA DATE NULL;
--   AR_ELIMINADO NUMBER(1) NULL def 0.
-- * SSI_FAMILIA_INTEGRANTES: FI_ID_INTEGRANTE NOT NULL; PF_ID_FAMILIA NUMBER NOT
--   NULL; CA_ID_PARENTESCO NUMBER NULL; FI_CUIDADOR NUMBER(1) NULL; FI_ELIMINADO
--   NUMBER(1) NULL def 0; FI_NOMBRES VARCHAR2(250); FI_PRIMER_APE VARCHAR2(250);
--   FI_SEGUNDO_APE VARCHAR2(250); FI_NUMERO_DOC VARCHAR2(50).
-- * SSI_CODIGOS_FAMILIAS: CF_ID_CODIGO NUMBER NOT NULL; SI_ID_SERVICIO NUMBER NOT
--   NULL; PF_ID_FAMILIA NUMBER NULL; FI_ID_INTEGRANTE NUMBER NULL; CF_CODIGO
--   VARCHAR2(50) NOT NULL; CF_TIPO_CODIGO NUMBER(1) NULL def 0; CF_ESTADO
--   NUMBER(1) NULL def 1; CF_ELIMINADO NUMBER(1) NULL def 0.
-- * SSI_POTENCIALES_FAMILIAS: PF_ID_FAMILIA NUMBER NOT NULL; ZO_ID_ZONA NUMBER
--   NULL; SI_ID_SERVICIO NUMBER NULL; PF_ELIMINADO NUMBER(1) NULL def 0.
-- * SSI_ZONA_INTERVENCION: ZO_ID_ZONA NUMBER NOT NULL; SI_ID_SERVICIO NUMBER NULL;
--   ZO_DESCRIPCION VARCHAR2(350) NULL; ZO_ELIMINADO NUMBER(1) NULL def 0.
-- * TGCATALOGO: IDCATALOGO NUMBER NOT NULL; CATDESCRIPCION VARCHAR2(500) NOT NULL.
-- =============================================================
-- COLUMNAS Y MAPEO PREGUNTA -> ALIAS (orden del cursor, 34)
-- NRO (derivado), COD_ZON, ZONA_INTERVENCION, CODIGO_FAMILIA, NOMBRE_CUIDADOR,
-- DNI, PARENTESCO_NNA.
-- 4351 NOMBRES_APELLIDOS | 4352 SEXO | 4353 DIRECCION | 4354 DISTRITO |
-- 4355 FECHA
-- 4356 P01_HABLAR_VS_LEVANTAR_VOZ | 4357 P02_GRITAR_INSULTAR |
-- 4358 P03_CALMARME_ANTES | 4359 P04_HOMBRES_LIMPIEZA |
-- 4360 P05_CORREGIR_SIN_PEGAR | 4361 P06_ORDENES_RESPETO |
-- 4362 P07_FORMAS_CALMARME | 4363 P08_PEDIR_APOYO |
-- 4364 P09_ENTORNO_SIN_GOLPES | 4365 P10_ENTORNO_RESPETO |
-- 4366 P11_HIJAS_ESTUDIAR | 4367 P12_FAMILIA_TAREAS |
-- 4368 P13_EXPLICAR_CONDUCTA | 4369 P14_LABORES_IGUALES |
-- 4370 P15_JUGAR_COMPARTIR | 4371 P16_TIEMPO_TRANQUILIDAD
-- 4373 PUNTAJE_TOTAL | 4374 NIVEL_LOGRO | 4375 MOTIVACION | 4376 CAPACIDAD |
-- 4377 OPORTUNIDAD | 4378 PRACTICAS
-- =============================================================
-- INFERENCIAS DE JOIN (NO FK CONFIRMADAS POR CATALOGO)
-- * ar.AP_ID_PREGUNTA = ap.AP_ID_PREGUNTA: 95%; mismo nombre y tipo NUMBER;
--   precedente 007. N:1 esperado; INNER.
-- * ar.FI_ID_INTEGRANTE = fi.FI_ID_INTEGRANTE: 95%; precedente 007. LEFT porque
--   ar.FI_ID_INTEGRANTE es nullable (sujeto familiar).
-- * fi.PF_ID_FAMILIA y ar.PF_ID_FAMILIA: comparacion de discordancia, no JOIN.
-- * pf.PF_ID_FAMILIA = fic.PF_ID_FAMILIA: 95%; precedentes 007 y 016. N:1.
-- * pf.ZO_ID_ZONA = zi.ZO_ID_ZONA: 95%; precedentes 007 y 016. LEFT; zona NULL
--   o inactiva conserva la ficha sin filtro de zona.
-- * cf.PF_ID_FAMILIA = fic.PF_ID_FAMILIA (codigos RN = 1): 95%; precedente 007.
--   N:0..1 tras el ROW_NUMBER.
-- * cui.CA_ID_PARENTESCO = cat.IDCATALOGO: 90%; precedente 007. N:1, LEFT.
-- * Unicidad de PF_ID_FAMILIA, ZO_ID_ZONA, IDCATALOGO y un unico cuidador por
--   familia: supuesto funcional, NO constraint acreditada por catalogo. No se
--   oculta con DISTINCT, MAX ni primera fila.
-- =============================================================
-- SUPUESTOS Y RIESGOS
-- * 4372 excluido: no aparece en las capturas del anexo (probable cabecera de
--   seccion no persistida, como 1345..1348 en 007). Si existe en
--   SSI_ANEXOS_PREGUNTAS con servicio 2 y anexo 29, requiere decision para
--   anadir su columna.
-- * Se asume que 4373..4378 tienen AP_NUM_ANEXO = 29 y SI_ID_SERVICIO = 2,
--   porque el filtro de ap aplica a todos los IDs. Si pertenecen a otro anexo,
--   el baremo queda NULL sin error.
-- * Orden y numeracion P01..P16 siguen el orden de AP_ID_PREGUNTA; no verificado
--   contra AP_NUM_PREGUNTA (sin datos de catalogo).
-- * FECHA (4355) sin normalizar: el filtro usa AR_FECHA_REGISTRA, no la fecha
--   declarada en la respuesta.
-- * Latest no es snapshot historico. Texto NULL vigente no recupera la respuesta
--   anterior. AR_FECHA_REGISTRA es nullable: un registro NULL solo entra sin
--   limites de fecha.
-- * Pre-validacion y OPEN son SELECT separados (READ COMMITTED puede ver
--   snapshots distintos). El OPEN excluye nuevos conflictos con NOT EXISTS.
-- * El error -20001 de la pre-validacion se reempaqueta como -20999 por WHEN
--   OTHERS; su texto original queda en el diagnostico.
-- * Posibles full scans en SSI_ANEXOS_RESPUESTAS, en cuidadores (COUNT OVER
--   sobre SSI_FAMILIA_INTEGRANTES) y en codigos. Filtros OR-NULL de fecha y
--   zona. Ordenamientos de latest y del conjunto final. Indices no acreditados.
-- * Cursor vacio no lanza NO_DATA_FOUND; los errores de FETCH corresponden al
--   caller, responsable de consumir y cerrar el cursor.
-- * Revision solo estatica: NO compilado ni ejecutado en Oracle.
-- =============================================================

CREATE OR REPLACE PROCEDURE PRC_PUNCHE_CRIANZA_LISTAR (
   p_fecha_ini  IN DATE DEFAULT NULL,
   p_fecha_fin  IN DATE DEFAULT NULL,
   p_id_zona    IN NUMBER DEFAULT -1,
   p_cursor_out OUT SYS_REFCURSOR
)
IS
   v_id_servicio   SSI_ANEXOS_PREGUNTAS.SI_ID_SERVICIO%TYPE := 2;
   v_num_anexo     SSI_ANEXOS_PREGUNTAS.AP_NUM_ANEXO%TYPE := 29;
   v_conflictos    NUMBER;
   v_error_code    NUMBER;
   v_error_message VARCHAR2(4000);
   v_diagnostico   VARCHAR2(4000);
BEGIN
   -- Pre-validacion: familias del filtro con varios cuidadores o discordancia.
   WITH base AS (
      SELECT CASE WHEN ar.PF_ID_FAMILIA IS NOT NULL THEN ar.PF_ID_FAMILIA
            ELSE fi.PF_ID_FAMILIA END AS PF_ID_FAMILIA,
         ar.FI_ID_INTEGRANTE, ar.AP_ID_PREGUNTA, ar.AR_RESPUESTA,
         ar.AR_FECHA_REGISTRA, ar.AR_ID_RESPUESTA,
         CASE WHEN ar.PF_ID_FAMILIA IS NOT NULL
            AND fi.PF_ID_FAMILIA IS NOT NULL
            AND ar.PF_ID_FAMILIA <> fi.PF_ID_FAMILIA
            THEN 1 ELSE 0 END AS DISCORDANTE
      FROM SSI_ANEXOS_RESPUESTAS ar
      JOIN SSI_ANEXOS_PREGUNTAS ap
         ON ap.AP_ID_PREGUNTA = ar.AP_ID_PREGUNTA
      LEFT JOIN SSI_FAMILIA_INTEGRANTES fi
         ON fi.FI_ID_INTEGRANTE = ar.FI_ID_INTEGRANTE
      WHERE ap.SI_ID_SERVICIO = v_id_servicio
         AND ap.AP_NUM_ANEXO = v_num_anexo
         AND NVL(ap.AP_ELIMINADO, 0) = 0
         AND NVL(ar.AR_ELIMINADO, 0) = 0
         AND (ar.PF_ID_FAMILIA IS NOT NULL OR fi.PF_ID_FAMILIA IS NOT NULL)
         AND (ar.FI_ID_INTEGRANTE IS NULL
            OR (fi.FI_CUIDADOR = 1 AND NVL(fi.FI_ELIMINADO, 0) = 0))
         AND ar.AP_ID_PREGUNTA IN (
            4351, 4352, 4353, 4354, 4355, 4356, 4357, 4358, 4359,
            4360, 4361, 4362, 4363, 4364, 4365, 4366, 4367, 4368,
            4369, 4370, 4371, 4373, 4374, 4375, 4376, 4377, 4378
         )
   ), por_sujeto AS (
      SELECT bas.PF_ID_FAMILIA, bas.FI_ID_INTEGRANTE,
         bas.AP_ID_PREGUNTA, bas.AR_RESPUESTA, bas.AR_FECHA_REGISTRA,
         ROW_NUMBER() OVER (
            PARTITION BY bas.PF_ID_FAMILIA, bas.FI_ID_INTEGRANTE, bas.AP_ID_PREGUNTA
            ORDER BY bas.AR_FECHA_REGISTRA DESC NULLS LAST, bas.AR_ID_RESPUESTA DESC
         ) AS RN_SUJETO
      FROM base bas
   ), ordenadas AS (
      SELECT ps.PF_ID_FAMILIA, ps.AP_ID_PREGUNTA, ps.AR_RESPUESTA,
         ps.AR_FECHA_REGISTRA,
         ROW_NUMBER() OVER (
            PARTITION BY ps.PF_ID_FAMILIA, ps.AP_ID_PREGUNTA
            ORDER BY CASE WHEN ps.FI_ID_INTEGRANTE IS NOT NULL THEN 0 ELSE 1 END
         ) AS RN
      FROM por_sujeto ps
      WHERE ps.RN_SUJETO = 1
   ), fichas AS (
      SELECT ord.PF_ID_FAMILIA,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4351 THEN ord.AR_RESPUESTA END) AS NOMBRES_APELLIDOS,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4352 THEN ord.AR_RESPUESTA END) AS SEXO,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4353 THEN ord.AR_RESPUESTA END) AS DIRECCION,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4354 THEN ord.AR_RESPUESTA END) AS DISTRITO,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4355 THEN ord.AR_RESPUESTA END) AS FECHA,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4356 THEN ord.AR_RESPUESTA END) AS P01_HABLAR_VS_LEVANTAR_VOZ,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4357 THEN ord.AR_RESPUESTA END) AS P02_GRITAR_INSULTAR,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4358 THEN ord.AR_RESPUESTA END) AS P03_CALMARME_ANTES,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4359 THEN ord.AR_RESPUESTA END) AS P04_HOMBRES_LIMPIEZA,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4360 THEN ord.AR_RESPUESTA END) AS P05_CORREGIR_SIN_PEGAR,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4361 THEN ord.AR_RESPUESTA END) AS P06_ORDENES_RESPETO,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4362 THEN ord.AR_RESPUESTA END) AS P07_FORMAS_CALMARME,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4363 THEN ord.AR_RESPUESTA END) AS P08_PEDIR_APOYO,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4364 THEN ord.AR_RESPUESTA END) AS P09_ENTORNO_SIN_GOLPES,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4365 THEN ord.AR_RESPUESTA END) AS P10_ENTORNO_RESPETO,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4366 THEN ord.AR_RESPUESTA END) AS P11_HIJAS_ESTUDIAR,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4367 THEN ord.AR_RESPUESTA END) AS P12_FAMILIA_TAREAS,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4368 THEN ord.AR_RESPUESTA END) AS P13_EXPLICAR_CONDUCTA,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4369 THEN ord.AR_RESPUESTA END) AS P14_LABORES_IGUALES,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4370 THEN ord.AR_RESPUESTA END) AS P15_JUGAR_COMPARTIR,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4371 THEN ord.AR_RESPUESTA END) AS P16_TIEMPO_TRANQUILIDAD,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4373 THEN ord.AR_RESPUESTA END) AS PUNTAJE_TOTAL,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4374 THEN ord.AR_RESPUESTA END) AS NIVEL_LOGRO,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4375 THEN ord.AR_RESPUESTA END) AS MOTIVACION,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4376 THEN ord.AR_RESPUESTA END) AS CAPACIDAD,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4377 THEN ord.AR_RESPUESTA END) AS OPORTUNIDAD,
         MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4378 THEN ord.AR_RESPUESTA END) AS PRACTICAS,
         MAX(CASE WHEN (p_fecha_ini IS NULL OR ord.AR_FECHA_REGISTRA >= p_fecha_ini)
            AND (p_fecha_fin IS NULL OR ord.AR_FECHA_REGISTRA < p_fecha_fin + 1)
            THEN 1 ELSE 0 END) AS FILTRO_FECHA_CUMPLE
      FROM ordenadas ord
      WHERE ord.RN = 1
      GROUP BY ord.PF_ID_FAMILIA
   ), cuidadores AS (
      SELECT fi.PF_ID_FAMILIA, fi.CA_ID_PARENTESCO,
         fi.FI_NOMBRES, fi.FI_PRIMER_APE, fi.FI_SEGUNDO_APE, fi.FI_NUMERO_DOC,
         COUNT(*) OVER (PARTITION BY fi.PF_ID_FAMILIA) AS CANTIDAD
      FROM SSI_FAMILIA_INTEGRANTES fi
      WHERE fi.FI_CUIDADOR = 1
         AND NVL(fi.FI_ELIMINADO, 0) = 0
   )
   SELECT COUNT(*) INTO v_conflictos
   FROM fichas fic
   JOIN SSI_POTENCIALES_FAMILIAS pf
      ON pf.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
   LEFT JOIN SSI_ZONA_INTERVENCION zi
      ON zi.ZO_ID_ZONA = pf.ZO_ID_ZONA
      AND zi.SI_ID_SERVICIO = v_id_servicio
      AND NVL(zi.ZO_ELIMINADO, 0) = 0
   WHERE pf.SI_ID_SERVICIO = v_id_servicio
      AND NVL(pf.PF_ELIMINADO, 0) = 0
      AND (EXISTS (
            SELECT 1 FROM cuidadores cux
            WHERE cux.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
               AND cux.CANTIDAD > 1
         )
         OR EXISTS (
            SELECT 1 FROM base bas
            WHERE bas.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
               AND bas.DISCORDANTE = 1
         ))
      AND (p_id_zona IS NULL OR p_id_zona = -1 OR zi.ZO_ID_ZONA = p_id_zona)
      AND fic.FILTRO_FECHA_CUMPLE = 1
      AND (p_fecha_ini IS NULL OR p_fecha_fin IS NULL OR p_fecha_ini <= p_fecha_fin);

   IF v_conflictos > 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
         'Anexo 29: multiples cuidadores o familias discordantes en '
         || TO_CHAR(v_conflictos) || ' familias del reporte.');
   END IF;

   OPEN p_cursor_out FOR
      WITH base AS (
         SELECT CASE WHEN ar.PF_ID_FAMILIA IS NOT NULL THEN ar.PF_ID_FAMILIA
               ELSE fi.PF_ID_FAMILIA END AS PF_ID_FAMILIA,
            ar.FI_ID_INTEGRANTE, ar.AP_ID_PREGUNTA, ar.AR_RESPUESTA,
            ar.AR_FECHA_REGISTRA, ar.AR_ID_RESPUESTA,
            CASE WHEN ar.PF_ID_FAMILIA IS NOT NULL
               AND fi.PF_ID_FAMILIA IS NOT NULL
               AND ar.PF_ID_FAMILIA <> fi.PF_ID_FAMILIA
               THEN 1 ELSE 0 END AS DISCORDANTE
         FROM SSI_ANEXOS_RESPUESTAS ar
         JOIN SSI_ANEXOS_PREGUNTAS ap
            ON ap.AP_ID_PREGUNTA = ar.AP_ID_PREGUNTA
         LEFT JOIN SSI_FAMILIA_INTEGRANTES fi
            ON fi.FI_ID_INTEGRANTE = ar.FI_ID_INTEGRANTE
         WHERE ap.SI_ID_SERVICIO = v_id_servicio
            AND ap.AP_NUM_ANEXO = v_num_anexo
            AND NVL(ap.AP_ELIMINADO, 0) = 0
            AND NVL(ar.AR_ELIMINADO, 0) = 0
            AND (ar.PF_ID_FAMILIA IS NOT NULL OR fi.PF_ID_FAMILIA IS NOT NULL)
            AND (ar.FI_ID_INTEGRANTE IS NULL
               OR (fi.FI_CUIDADOR = 1 AND NVL(fi.FI_ELIMINADO, 0) = 0))
            AND ar.AP_ID_PREGUNTA IN (
               4351, 4352, 4353, 4354, 4355, 4356, 4357, 4358, 4359,
               4360, 4361, 4362, 4363, 4364, 4365, 4366, 4367, 4368,
               4369, 4370, 4371, 4373, 4374, 4375, 4376, 4377, 4378
            )
      ), por_sujeto AS (
         SELECT bas.PF_ID_FAMILIA, bas.FI_ID_INTEGRANTE,
            bas.AP_ID_PREGUNTA, bas.AR_RESPUESTA, bas.AR_FECHA_REGISTRA,
            ROW_NUMBER() OVER (
               PARTITION BY bas.PF_ID_FAMILIA, bas.FI_ID_INTEGRANTE, bas.AP_ID_PREGUNTA
               ORDER BY bas.AR_FECHA_REGISTRA DESC NULLS LAST, bas.AR_ID_RESPUESTA DESC
            ) AS RN_SUJETO
         FROM base bas
      ), ordenadas AS (
         SELECT ps.PF_ID_FAMILIA, ps.AP_ID_PREGUNTA, ps.AR_RESPUESTA,
            ps.AR_FECHA_REGISTRA,
            ROW_NUMBER() OVER (
               PARTITION BY ps.PF_ID_FAMILIA, ps.AP_ID_PREGUNTA
               ORDER BY CASE WHEN ps.FI_ID_INTEGRANTE IS NOT NULL THEN 0 ELSE 1 END
            ) AS RN
         FROM por_sujeto ps
         WHERE ps.RN_SUJETO = 1
      ), fichas AS (
         SELECT ord.PF_ID_FAMILIA,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4351 THEN ord.AR_RESPUESTA END) AS NOMBRES_APELLIDOS,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4352 THEN ord.AR_RESPUESTA END) AS SEXO,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4353 THEN ord.AR_RESPUESTA END) AS DIRECCION,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4354 THEN ord.AR_RESPUESTA END) AS DISTRITO,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4355 THEN ord.AR_RESPUESTA END) AS FECHA,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4356 THEN ord.AR_RESPUESTA END) AS P01_HABLAR_VS_LEVANTAR_VOZ,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4357 THEN ord.AR_RESPUESTA END) AS P02_GRITAR_INSULTAR,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4358 THEN ord.AR_RESPUESTA END) AS P03_CALMARME_ANTES,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4359 THEN ord.AR_RESPUESTA END) AS P04_HOMBRES_LIMPIEZA,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4360 THEN ord.AR_RESPUESTA END) AS P05_CORREGIR_SIN_PEGAR,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4361 THEN ord.AR_RESPUESTA END) AS P06_ORDENES_RESPETO,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4362 THEN ord.AR_RESPUESTA END) AS P07_FORMAS_CALMARME,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4363 THEN ord.AR_RESPUESTA END) AS P08_PEDIR_APOYO,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4364 THEN ord.AR_RESPUESTA END) AS P09_ENTORNO_SIN_GOLPES,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4365 THEN ord.AR_RESPUESTA END) AS P10_ENTORNO_RESPETO,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4366 THEN ord.AR_RESPUESTA END) AS P11_HIJAS_ESTUDIAR,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4367 THEN ord.AR_RESPUESTA END) AS P12_FAMILIA_TAREAS,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4368 THEN ord.AR_RESPUESTA END) AS P13_EXPLICAR_CONDUCTA,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4369 THEN ord.AR_RESPUESTA END) AS P14_LABORES_IGUALES,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4370 THEN ord.AR_RESPUESTA END) AS P15_JUGAR_COMPARTIR,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4371 THEN ord.AR_RESPUESTA END) AS P16_TIEMPO_TRANQUILIDAD,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4373 THEN ord.AR_RESPUESTA END) AS PUNTAJE_TOTAL,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4374 THEN ord.AR_RESPUESTA END) AS NIVEL_LOGRO,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4375 THEN ord.AR_RESPUESTA END) AS MOTIVACION,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4376 THEN ord.AR_RESPUESTA END) AS CAPACIDAD,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4377 THEN ord.AR_RESPUESTA END) AS OPORTUNIDAD,
            MAX(CASE WHEN ord.AP_ID_PREGUNTA = 4378 THEN ord.AR_RESPUESTA END) AS PRACTICAS,
            MAX(CASE WHEN (p_fecha_ini IS NULL OR ord.AR_FECHA_REGISTRA >= p_fecha_ini)
               AND (p_fecha_fin IS NULL OR ord.AR_FECHA_REGISTRA < p_fecha_fin + 1)
               THEN 1 ELSE 0 END) AS FILTRO_FECHA_CUMPLE
         FROM ordenadas ord
         WHERE ord.RN = 1
         GROUP BY ord.PF_ID_FAMILIA
      ), cuidadores AS (
         SELECT fi.PF_ID_FAMILIA, fi.CA_ID_PARENTESCO,
            fi.FI_NOMBRES, fi.FI_PRIMER_APE, fi.FI_SEGUNDO_APE, fi.FI_NUMERO_DOC,
            COUNT(*) OVER (PARTITION BY fi.PF_ID_FAMILIA) AS CANTIDAD
         FROM SSI_FAMILIA_INTEGRANTES fi
         WHERE fi.FI_CUIDADOR = 1
            AND NVL(fi.FI_ELIMINADO, 0) = 0
      ), codigos AS (
         SELECT cf.PF_ID_FAMILIA, cf.CF_CODIGO,
            ROW_NUMBER() OVER (
               PARTITION BY cf.PF_ID_FAMILIA
               ORDER BY cf.CF_ID_CODIGO DESC
            ) AS RN_CODIGO
         FROM SSI_CODIGOS_FAMILIAS cf
         WHERE cf.SI_ID_SERVICIO = v_id_servicio
            AND cf.CF_TIPO_CODIGO = 1
            AND cf.CF_ESTADO = 1
            AND cf.CF_ELIMINADO = 0
            AND cf.FI_ID_INTEGRANTE IS NULL
      )
      SELECT
         ROW_NUMBER() OVER (
            ORDER BY zi.ZO_ID_ZONA NULLS LAST, fic.PF_ID_FAMILIA
         ) AS NRO,
         zi.ZO_ID_ZONA AS COD_ZON,
         zi.ZO_DESCRIPCION AS ZONA_INTERVENCION,
         cod.CF_CODIGO AS CODIGO_FAMILIA,
         TRIM(TRIM(cui.FI_NOMBRES)
            || CASE WHEN TRIM(cui.FI_PRIMER_APE) IS NOT NULL
               THEN ' ' || TRIM(cui.FI_PRIMER_APE) END
            || CASE WHEN TRIM(cui.FI_SEGUNDO_APE) IS NOT NULL
               THEN ' ' || TRIM(cui.FI_SEGUNDO_APE) END) AS NOMBRE_CUIDADOR,
         cui.FI_NUMERO_DOC AS DNI,
         cat.CATDESCRIPCION AS PARENTESCO_NNA,
         fic.NOMBRES_APELLIDOS,
         fic.SEXO,
         fic.DIRECCION,
         fic.DISTRITO,
         fic.FECHA,
         fic.P01_HABLAR_VS_LEVANTAR_VOZ,
         fic.P02_GRITAR_INSULTAR,
         fic.P03_CALMARME_ANTES,
         fic.P04_HOMBRES_LIMPIEZA,
         fic.P05_CORREGIR_SIN_PEGAR,
         fic.P06_ORDENES_RESPETO,
         fic.P07_FORMAS_CALMARME,
         fic.P08_PEDIR_APOYO,
         fic.P09_ENTORNO_SIN_GOLPES,
         fic.P10_ENTORNO_RESPETO,
         fic.P11_HIJAS_ESTUDIAR,
         fic.P12_FAMILIA_TAREAS,
         fic.P13_EXPLICAR_CONDUCTA,
         fic.P14_LABORES_IGUALES,
         fic.P15_JUGAR_COMPARTIR,
         fic.P16_TIEMPO_TRANQUILIDAD,
         fic.PUNTAJE_TOTAL,
         fic.NIVEL_LOGRO,
         fic.MOTIVACION,
         fic.CAPACIDAD,
         fic.OPORTUNIDAD,
         fic.PRACTICAS
      FROM fichas fic
      JOIN SSI_POTENCIALES_FAMILIAS pf
         ON pf.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
      LEFT JOIN SSI_ZONA_INTERVENCION zi
         ON zi.ZO_ID_ZONA = pf.ZO_ID_ZONA
         AND zi.SI_ID_SERVICIO = v_id_servicio
         AND NVL(zi.ZO_ELIMINADO, 0) = 0
      LEFT JOIN cuidadores cui
         ON cui.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
         AND cui.CANTIDAD = 1
      LEFT JOIN TGCATALOGO cat
         ON cat.IDCATALOGO = cui.CA_ID_PARENTESCO
      LEFT JOIN codigos cod
         ON cod.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
         AND cod.RN_CODIGO = 1
      WHERE pf.SI_ID_SERVICIO = v_id_servicio
         AND NVL(pf.PF_ELIMINADO, 0) = 0
         AND NOT EXISTS (
            SELECT 1 FROM cuidadores cux
            WHERE cux.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
               AND cux.CANTIDAD > 1
         )
         AND NOT EXISTS (
            SELECT 1 FROM base bas
            WHERE bas.PF_ID_FAMILIA = fic.PF_ID_FAMILIA
               AND bas.DISCORDANTE = 1
         )
         AND (p_id_zona IS NULL OR p_id_zona = -1 OR zi.ZO_ID_ZONA = p_id_zona)
         AND fic.FILTRO_FECHA_CUMPLE = 1
         AND (p_fecha_ini IS NULL OR p_fecha_fin IS NULL OR p_fecha_ini <= p_fecha_fin)
      ORDER BY zi.ZO_ID_ZONA NULLS LAST, fic.PF_ID_FAMILIA;
EXCEPTION
   WHEN OTHERS THEN
      v_error_code := SQLCODE;
      v_error_message := SQLERRM;
      v_diagnostico := 'Error en PRC_PUNCHE_CRIANZA_LISTAR ['
         || TO_CHAR(v_error_code, 'FM9999999990') || ']: ' || v_error_message;
      -- Recortar por caracteres completos hasta satisfacer el limite de 2048 BYTES.
      WHILE LENGTHB(v_diagnostico) > 2048 LOOP
         v_diagnostico := SUBSTR(v_diagnostico, 1, LENGTH(v_diagnostico) - 1);
      END LOOP;
      RAISE_APPLICATION_ERROR(-20999, v_diagnostico, TRUE);
END PRC_PUNCHE_CRIANZA_LISTAR;
/

-- ! COMMIT;

-- =============================================================
-- INVOCACIONES MANUALES SEPARADAS - COMENTADAS, NO EJECUTADAS
-- Requieren Oracle 12c+ y cliente compatible con resultados implicitos
-- de DBMS_SQL.RETURN_RESULT. Descomentar SOLO un bloque en un flujo autorizado.
-- No hay IDs de zona ficticios: usar -1/NULL o un ID conocido por el caller.
-- El caller es responsable de consumir y cerrar el cursor.
-- =============================================================

-- Caso 1: sin filtros; defaults conservados, notacion nombrada.
-- DECLARE
--    v_cursor SYS_REFCURSOR;
-- BEGIN
--    PRC_PUNCHE_CRIANZA_LISTAR(
--       p_cursor_out => v_cursor
--    );
--    DBMS_SQL.RETURN_RESULT(v_cursor);
-- END;
-- /

-- Caso 2: dias completos a medianoche; todas las zonas (-1).
-- DECLARE
--    v_cursor SYS_REFCURSOR;
-- BEGIN
--    PRC_PUNCHE_CRIANZA_LISTAR(
--       p_fecha_ini  => DATE '2026-09-01',
--       p_fecha_fin  => DATE '2026-09-30',
--       p_id_zona    => -1,
--       p_cursor_out => v_cursor
--    );
--    DBMS_SQL.RETURN_RESULT(v_cursor);
-- END;
-- /

-- Caso 3: extremo inicial abierto; zona NULL equivale a todas.
-- DECLARE
--    v_cursor SYS_REFCURSOR;
-- BEGIN
--    PRC_PUNCHE_CRIANZA_LISTAR(
--       p_fecha_ini  => NULL,
--       p_fecha_fin  => DATE '2026-09-30',
--       p_id_zona    => NULL,
--       p_cursor_out => v_cursor
--    );
--    DBMS_SQL.RETURN_RESULT(v_cursor);
-- END;
-- /
