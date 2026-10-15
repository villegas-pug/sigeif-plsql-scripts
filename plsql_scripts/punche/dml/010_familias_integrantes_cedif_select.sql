-- =============================================================
-- Tipo     : SELECT (consulta de solo lectura, sin parametros)
-- Proposito: Listado de integrantes de familias del servicio CEDIF
--            (SI_ID_SERVICIO = 1), con datos de servicio, unidad
--            organica (con su ubigeo) y familia. Variante CEDIF de
--            009_familias_integrantes_select.sql.
-- Grano    : UNA FILA POR INTEGRANTE ACTIVO (SSI_FAMILIA_INTEGRANTES),
--            repitiendo servicio, unidad organica y familia en cada fila.
-- =============================================================
-- RIESGO DE DATOS PERSONALES
-- * NUMERO_DOCUMENTO_INTEGRANTE (FI_NUMERO_DOC), junto con nombres,
--   apellidos y fecha de nacimiento, es dato personal. Uso restringido
--   de la salida: no distribuir ni almacenar fuera del fin autorizado.
-- =============================================================
-- CONTRATO Y DECISIONES
-- * Vigencia estricta: FI/PF/UO_ESTADO = 1 y FI/PF/UO_ELIMINADO = 0
--   (UORESTADO y UORELIMINADO en la unidad organica). Un NULL en esos
--   flags excluye la fila. Politica alineada con el 009 y con
--   punche/procedures/009_sp_composicion_familiar_listar.sql.
-- * Servicio: pf.SI_ID_SERVICIO = 1 (CEDIF), tambien en la CTE de codigos.
-- * CEDIF no tiene zona de intervencion: se usa la unidad organica
--   (pf.UO_ID_UNIDADORGANICA -> TGUNIDADORGANICA.IDUNIDADORGANICA).
--   INNER JOIN: una familia sin unidad organica o con unidad no vigente
--   (UORESTADO <> 1 o UORELIMINADO <> 0) queda EXCLUIDA del resultado,
--   igual que la zona en el 009.
-- * Codigo familiar vigente: SSI_CODIGOS_FAMILIAS con CF_TIPO_CODIGO = 1
--   (Familia; Temporal = 0, NNA = 2, segun ddl_ssi_inabif_v1.sql),
--   CF_ESTADO = 1 y CF_ELIMINADO = 0. ROW_NUMBER por familia y servicio,
--   CF_FECHA_REGISTRA DESC NULLS LAST y CF_ID_CODIGO DESC como desempate.
--   LEFT JOIN con RN = 1 y servicio de la familia: sin codigo queda NULL.
-- * RIESGO CODIGO_FAMILIA NULL EN CEDIF: no hay evidencia confirmada de
--   que todas las familias CEDIF tengan codigo tipo 1. Evidencia local
--   parcial en usps_ssi_inabif_v1.sql (USP_GENERAR_CODIGO_FAMILIA,
--   ~lineas 1943-2112): admite p_id_servicio = 1 (CEDIF); genera primero un
--   codigo temporal (tipo 0, prefijo TMP) y solo despues el principal
--   (tipo 1 para familia, 2 para integrante). Una familia CEDIF que aun
--   no obtuvo su codigo principal tendra solo tipo 0 y saldra con
--   CODIGO_FAMILIA NULL. Los codigos de ejemplo de
--   cedif/dml/ddl_observaciones_cedif_1.sql (p. ej. '150110245TMP00038N04',
--   tipo temporal de integrante) son coherentes con ese flujo. La
--   cobertura real de tipo 1 por familia CEDIF no se pudo verificar sin
--   ejecutar; confirmar en el resultado cuantos CODIGO_FAMILIA son NULL.
-- * Ubigeo de la unidad: uo.UOR_UBIGEO (VARCHAR2(6)) = ub.U_ID_UBIGEO
--   (CHAR(6), PK segun ddl_ssi_inabif_v1.sql); LEFT JOIN, sin ubigeo
--   resoluble queda NULL. Precedente: usps_ssi_inabif_v1.sql (la unidad
--   organica aporta uo.UOR_UBIGEO en USP_GENERAR_CODIGO_FAMILIA).
--   CHAR vs VARCHAR2: Oracle compara sin relleno cuando un lado es
--   VARCHAR2, por lo que '150101' = '150101' coincide. Con longitud 6 en
--   ambas columnas el padding no afecta el JOIN; solo un UOR_UBIGEO con
--   menos de 6 caracteres o con espacios sobrantes no coincidiria y daria
--   ubigeo NULL, sin perder la fila (LEFT JOIN). No se aplica funcion a
--   la columna de JOIN para no inhibir indices.
-- * NOMBRE_UNIDAD_ORGANICA: UORNOMBRE es NVARCHAR2(240). Se devuelve SIN
--   TO_CHAR: el SELECT no mezcla tipos (sin UNION ni CASE con VARCHAR2),
--   por lo que no hay conversion implicita, y TO_CHAR podria degradar
--   caracteres fuera del juego de caracteres de la base. Precedente sin
--   conversion: acercandonos/rpts_acercandonos_v1.sql (u.UORNOMBRE).
-- * Lookups TGCATALOGO.IDCATALOGO -> CATDESCRIPCION con LEFT JOIN y sin
--   filtro de vigencia (CATESTADO/CATELIMINADO): se describe el valor
--   registrado aunque su opcion ya no este activa. ID sin lookup = NULL.
-- * Idioma y lengua materna van en columnas SEPARADAS (IDIOMA y
--   LENGUA_MATERNA), sin depender de FI_CUIDADOR ni de fallback entre
--   ambas. Difiere del SP 009, que muestra una sola segun rol.
-- * Discapacidad: CA_TIENE_DISCAPACIDAD es indicador, no IDCATALOGO.
--   1 = SI, 0 = NO, otro/NULL = NULL. TIPO_DISCAPACIDAD (descripcion de
--   CA_ID_DISCAPACIDAD) solo si el indicador = 1, como en el SP 009.
-- * Fechas (PF_FEC_REGISTRA, FI_FEC_NAC): VARCHAR2(10) DD/MM/YYYY o
--   NULL, EXTRACT gregoriano, sin hora. EDAD es FI_EDAD sin recalcular.
-- * Orden: SI_ID_SERVICIO, IDUNIDADORGANICA, PF_ID_FAMILIA, FI_ID_INTEGRANTE.
-- * Para exportacion, usar solo la sentencia (WITH ... ;) sin esta
--   cabecera: el SELECT no contiene comentarios internos.
-- =============================================================
-- INFERENCIAS DE JOIN (NO FK CONFIRMADAS; el catalogo no lista FK)
-- * fi.PF_ID_FAMILIA = pf.PF_ID_FAMILIA: 95%, mismo nombre y tipo NUMBER.
-- * pf.UO_ID_UNIDADORGANICA = uo.IDUNIDADORGANICA: 90%, ambos NUMBER y
--   precedente usps_ssi_inabif_v1.sql ~linea 1978 (LEFT JOIN
--   f.UO_ID_UNIDADORGANICA = uo.IDUNIDADORGANICA); el nombre difiere,
--   por eso no 95%. Aqui es INNER JOIN con filtro de vigencia.
-- * pf.SI_ID_SERVICIO = sv.SI_ID_SERVICIO: 95%, mismo nombre y tipo.
-- * uo.UOR_UBIGEO = ub.U_ID_UBIGEO: 85%, VARCHAR2(6) contra CHAR(6) (mismo
--   largo, tipos de texto compatibles), nombres distintos y precedente
--   de uso de UOR_UBIGEO como ubigeo de la unidad en usps_ssi_inabif_v1.sql.
-- * cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA y cf.SI_ID_SERVICIO =
--   pf.SI_ID_SERVICIO: 95%, mismos nombres/tipos y precedentes de PUNCHE.
-- * fi.CA_ID_* = TGCATALOGO.IDCATALOGO: 95%, NUMBER y precedentes SP 009.
-- * Se espera N:1 en maestros y N:0..1 en lookups; si hay maestros
--   duplicados los JOIN multiplicarian filas (no se oculta con DISTINCT).
-- * Riesgos: posibles full table scans en SSI_FAMILIA_INTEGRANTES,
--   SSI_CODIGOS_FAMILIAS y TGUNIDADORGANICA; ordenamiento de codigos y
--   del resultado final.
-- =============================================================

WITH codigos_ordenados AS (
   SELECT
      cf.PF_ID_FAMILIA,
      cf.SI_ID_SERVICIO,
      cf.CF_CODIGO,
      ROW_NUMBER() OVER (
         PARTITION BY cf.PF_ID_FAMILIA, cf.SI_ID_SERVICIO
         ORDER BY cf.CF_FECHA_REGISTRA DESC NULLS LAST,
            cf.CF_ID_CODIGO DESC
      ) AS RN
   FROM SSI_CODIGOS_FAMILIAS cf
   WHERE cf.SI_ID_SERVICIO = 1
      AND cf.CF_TIPO_CODIGO = 1
      AND cf.CF_ESTADO = 1
      AND cf.CF_ELIMINADO = 0
)
SELECT
   pf.SI_ID_SERVICIO                           AS ID_SERVICIO,
   sv.SI_NOMBRE                                AS NOMBRE_SERVICIO,
   uo.IDUNIDADORGANICA                         AS ID_UNIDAD_ORGANICA,
   uo.UORNOMBRE                                AS NOMBRE_UNIDAD_ORGANICA,
   ub.U_DEPARTAMENTO                           AS DEPARTAMENTO_UNIDAD,
   ub.U_PROVINCIA                              AS PROVINCIA_UNIDAD,
   ub.U_DISTRITO                               AS DISTRITO_UNIDAD,
   pf.PF_ID_FAMILIA                            AS ID_FAMILIA,
   cf.CF_CODIGO                                AS CODIGO_FAMILIA,
   pf.PF_ESTADO_FAMILIA                        AS ESTADO_FAMILIA,
   CAST(CASE WHEN pf.PF_FEC_REGISTRA >= DATE '0001-01-01' THEN
      TO_CHAR(EXTRACT(DAY FROM pf.PF_FEC_REGISTRA), 'FM00', 'NLS_NUMERIC_CHARACTERS=''.,''') || '/'
      || TO_CHAR(EXTRACT(MONTH FROM pf.PF_FEC_REGISTRA), 'FM00', 'NLS_NUMERIC_CHARACTERS=''.,''') || '/'
      || TO_CHAR(EXTRACT(YEAR FROM pf.PF_FEC_REGISTRA), 'FM0000', 'NLS_NUMERIC_CHARACTERS=''.,''')
      ELSE NULL END AS VARCHAR2(10))           AS FECHA_REGISTRO_FAMILIA,
   fi.FI_ID_INTEGRANTE                         AS ID_INTEGRANTE,
   fi.FI_NOMBRES                               AS NOMBRES_INTEGRANTE,
   fi.FI_PRIMER_APE                            AS PRIMER_APELLIDO_INTEGRANTE,
   fi.FI_SEGUNDO_APE                           AS SEGUNDO_APELLIDO_INTEGRANTE,
   doc.CATDESCRIPCION                          AS TIPO_DOCUMENTO,
   fi.FI_NUMERO_DOC                            AS NUMERO_DOCUMENTO_INTEGRANTE,
   CAST(CASE WHEN fi.FI_FEC_NAC >= DATE '0001-01-01' THEN
      TO_CHAR(EXTRACT(DAY FROM fi.FI_FEC_NAC), 'FM00', 'NLS_NUMERIC_CHARACTERS=''.,''') || '/'
      || TO_CHAR(EXTRACT(MONTH FROM fi.FI_FEC_NAC), 'FM00', 'NLS_NUMERIC_CHARACTERS=''.,''') || '/'
      || TO_CHAR(EXTRACT(YEAR FROM fi.FI_FEC_NAC), 'FM0000', 'NLS_NUMERIC_CHARACTERS=''.,''')
      ELSE NULL END AS VARCHAR2(10))           AS FECHA_NACIMIENTO,
   fi.FI_EDAD                                  AS EDAD_INTEGRANTE,
   par.CATDESCRIPCION                          AS PARENTESCO,
   sex.CATDESCRIPCION                          AS SEXO,
   civ.CATDESCRIPCION                          AS ESTADO_CIVIL,
   inst.CATDESCRIPCION                         AS GRADO_INSTRUCCION,
   ocup.CATDESCRIPCION                         AS OCUPACION,
   idi.CATDESCRIPCION                          AS IDIOMA,
   lmat.CATDESCRIPCION                         AS LENGUA_MATERNA,
   etn.CATDESCRIPCION                          AS ETNIA,
   CASE fi.CA_TIENE_DISCAPACIDAD
      WHEN 1 THEN 'SI'
      WHEN 0 THEN 'NO'
      ELSE NULL
   END                                         AS TIENE_DISCAPACIDAD,
   CASE
      WHEN fi.CA_TIENE_DISCAPACIDAD = 1 THEN dis.CATDESCRIPCION
      ELSE NULL
   END                                         AS TIPO_DISCAPACIDAD,
   seg.CATDESCRIPCION                          AS TIPO_SEGURO
FROM SSI_FAMILIA_INTEGRANTES fi
JOIN SSI_POTENCIALES_FAMILIAS pf
   ON pf.PF_ID_FAMILIA = fi.PF_ID_FAMILIA
JOIN TGUNIDADORGANICA uo
   ON uo.IDUNIDADORGANICA = pf.UO_ID_UNIDADORGANICA
LEFT JOIN SSI_SERVICIOS_INABIF sv
   ON sv.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
LEFT JOIN SSI_UBIGEO_NOMBRES ub
   ON ub.U_ID_UBIGEO = uo.UOR_UBIGEO
LEFT JOIN codigos_ordenados cf
   ON cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA
   AND cf.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
   AND cf.RN = 1
LEFT JOIN TGCATALOGO par
   ON par.IDCATALOGO = fi.CA_ID_PARENTESCO
LEFT JOIN TGCATALOGO doc
   ON doc.IDCATALOGO = fi.CA_ID_TIPDOC
LEFT JOIN TGCATALOGO sex
   ON sex.IDCATALOGO = fi.CA_ID_SEXO
LEFT JOIN TGCATALOGO civ
   ON civ.IDCATALOGO = fi.CA_ID_ESTADO_CIVIL
LEFT JOIN TGCATALOGO inst
   ON inst.IDCATALOGO = fi.CA_ID_GRADO_INST
LEFT JOIN TGCATALOGO ocup
   ON ocup.IDCATALOGO = fi.CA_ID_OCUPACION
LEFT JOIN TGCATALOGO idi
   ON idi.IDCATALOGO = fi.CA_ID_IDIOMA
LEFT JOIN TGCATALOGO lmat
   ON lmat.IDCATALOGO = fi.CA_ID_LENGUA_MATERNA
LEFT JOIN TGCATALOGO etn
   ON etn.IDCATALOGO = fi.CA_ID_ETNIA
LEFT JOIN TGCATALOGO dis
   ON dis.IDCATALOGO = fi.CA_ID_DISCAPACIDAD
   AND fi.CA_TIENE_DISCAPACIDAD = 1
LEFT JOIN TGCATALOGO seg
   ON seg.IDCATALOGO = fi.CA_ID_TIPO_SEGURO
WHERE pf.SI_ID_SERVICIO = 1
   AND fi.FI_ESTADO = 1
   AND fi.FI_ELIMINADO = 0
   AND pf.PF_ESTADO = 1
   AND pf.PF_ELIMINADO = 0
   AND uo.UORESTADO = 1
   AND uo.UORELIMINADO = 0
ORDER BY pf.SI_ID_SERVICIO, uo.IDUNIDADORGANICA, pf.PF_ID_FAMILIA, fi.FI_ID_INTEGRANTE;
