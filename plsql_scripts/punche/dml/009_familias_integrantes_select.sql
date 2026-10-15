-- =============================================================
-- Tipo     : SELECT (consulta de solo lectura, sin parametros)
-- Proposito: Listado de integrantes de familias de los servicios
--            PUNCHE (SI_ID_SERVICIO = 2) y ACERCANDONOS (= 3), con
--            datos de servicio, zona de intervencion y familia.
-- Grano    : UNA FILA POR INTEGRANTE ACTIVO (SSI_FAMILIA_INTEGRANTES),
--            repitiendo servicio, zona y familia en cada fila.
-- =============================================================
-- RIESGO DE DATOS PERSONALES
-- * NUMERO_DOCUMENTO_INTEGRANTE (FI_NUMERO_DOC), junto con nombres,
--   apellidos y fecha de nacimiento, es dato personal. Uso restringido
--   de la salida: no distribuir ni almacenar fuera del fin autorizado.
-- =============================================================
-- CONTRATO Y DECISIONES
-- * Vigencia estricta: FI/PF/ZO_ESTADO = 1 y FI/PF/ZO_ELIMINADO = 0.
--   Un NULL en esos flags excluye la fila. Politica alineada con
--   punche/procedures/009_sp_composicion_familiar_listar.sql.
-- * Servicio: pf.SI_ID_SERVICIO IN (2, 3). El servicio de la zona no
--   sustituye al de la familia ni se filtra por separado.
-- * Codigo familiar vigente: SSI_CODIGOS_FAMILIAS con CF_TIPO_CODIGO = 1
--   (Familia; Temporal = 0, NNA = 2, segun ddl_ssi_inabif_v1.sql),
--   CF_ESTADO = 1 y CF_ELIMINADO = 0. ROW_NUMBER por familia y servicio,
--   CF_FECHA_REGISTRA DESC NULLS LAST y CF_ID_CODIGO DESC como desempate.
--   LEFT JOIN con RN = 1 y servicio de la familia: sin codigo queda NULL.
-- * Ubigeo de la zona: SSI_UBIGEO_NOMBRES.U_ID_UBIGEO (PK segun
--   ddl_ssi_inabif_v1.sql) = zi.UBI_ID_UBIGEO; LEFT JOIN, sin ubigeo
--   resoluble queda NULL. Precedente: usps_ssi_inabif_v1.sql.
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
-- * Orden: SI_ID_SERVICIO, ZO_ID_ZONA, PF_ID_FAMILIA, FI_ID_INTEGRANTE.
-- * Para exportacion, usar solo la sentencia (WITH ... ;) sin esta
--   cabecera: el SELECT no contiene comentarios internos.
-- =============================================================
-- INFERENCIAS DE JOIN (NO FK CONFIRMADAS; el catalogo no lista FK)
-- * fi.PF_ID_FAMILIA = pf.PF_ID_FAMILIA: 95%, mismo nombre y tipo NUMBER.
-- * pf.ZO_ID_ZONA = zi.ZO_ID_ZONA: 95%, mismo nombre y tipo NUMBER.
-- * pf.SI_ID_SERVICIO = sv.SI_ID_SERVICIO: 95%, mismo nombre y tipo.
-- * zi.UBI_ID_UBIGEO = ub.U_ID_UBIGEO: 90%, CHAR(6) en ambos lados y
--   precedente usps_ssi_inabif_v1.sql (z.UBI_ID_UBIGEO = uz.U_ID_UBIGEO).
-- * cf.PF_ID_FAMILIA = pf.PF_ID_FAMILIA y cf.SI_ID_SERVICIO =
--   pf.SI_ID_SERVICIO: 95%, mismos nombres/tipos y precedentes de PUNCHE.
-- * fi.CA_ID_* = TGCATALOGO.IDCATALOGO: 95%, NUMBER y precedentes SP 009.
-- * Se espera N:1 en maestros y N:0..1 en lookups; si hay maestros
--   duplicados los JOIN multiplicarian filas (no se oculta con DISTINCT).
-- * Riesgos: posibles full table scans en SSI_FAMILIA_INTEGRANTES y
--   SSI_CODIGOS_FAMILIAS; ordenamiento de codigos y del resultado final.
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
   WHERE cf.SI_ID_SERVICIO IN (2, 3)
      AND cf.CF_TIPO_CODIGO = 1
      AND cf.CF_ESTADO = 1
      AND cf.CF_ELIMINADO = 0
)
SELECT
   pf.SI_ID_SERVICIO                           AS ID_SERVICIO,
   sv.SI_NOMBRE                                AS NOMBRE_SERVICIO,
   zi.ZO_ID_ZONA                               AS ID_ZONA,
   zi.ZO_DESCRIPCION                           AS DESCRIPCION_ZONA,
   ub.U_DEPARTAMENTO                           AS DEPARTAMENTO_ZONA,
   ub.U_PROVINCIA                              AS PROVINCIA_ZONA,
   ub.U_DISTRITO                               AS DISTRITO_ZONA,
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
JOIN SSI_ZONA_INTERVENCION zi
   ON zi.ZO_ID_ZONA = pf.ZO_ID_ZONA
LEFT JOIN SSI_SERVICIOS_INABIF sv
   ON sv.SI_ID_SERVICIO = pf.SI_ID_SERVICIO
LEFT JOIN SSI_UBIGEO_NOMBRES ub
   ON ub.U_ID_UBIGEO = zi.UBI_ID_UBIGEO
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
WHERE pf.SI_ID_SERVICIO IN (2, 3)
   AND fi.FI_ESTADO = 1
   AND fi.FI_ELIMINADO = 0
   AND pf.PF_ESTADO = 1
   AND pf.PF_ELIMINADO = 0
   AND zi.ZO_ESTADO = 1
   AND zi.ZO_ELIMINADO = 0
ORDER BY pf.SI_ID_SERVICIO, zi.ZO_ID_ZONA, pf.PF_ID_FAMILIA, fi.FI_ID_INTEGRANTE;
