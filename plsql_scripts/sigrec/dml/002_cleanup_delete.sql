-- =============================================================
-- Archivo   : sigrec/dml/002_cleanup_delete.sql
-- Propósito : LIMPIEZA DESTRUCTIVA del módulo SIGREC: borrado físico
--             (DELETE sin WHERE) de las 22 tablas de negocio SGR_*,
--             en orden hijos -> padres, para reiniciar la data
--             funcional (centros, módulos, ambientes, bienes,
--             incidentes, bajas, reposiciones, servicios, periodos,
--             hechos, vehículos, itinerarios, combustible,
--             mantenimiento, fotos, precios, intervenciones).
-- Incluidas : 1 SGR_BIEN_IMPLICADO, 2 SGR_ATENCION, 3 SGR_HISTORIAL_BIEN,
--             4 SGR_REPOSICION, 5 SGR_BAJA, 6 SGR_COMBUSTIBLE,
--             7 SGR_ITINERARIO, 8 SGR_MANTENIMIENTO, 9 SGR_FOTO,
--             10 SGR_INVENTARIO_PREVIO, 11 SGR_INCIDENTE, 12 SGR_HECHO,
--             13 SGR_PERIODO, 14 SGR_SERVICIO, 15 SGR_VEHICULO,
--             16 SGR_BIEN, 17 SGR_ELEMENTO, 18 SGR_INTERVENCION,
--             19 SGR_PRECIO, 20 SGR_AMBIENTE, 21 SGR_MODULO,
--             22 SGR_CENTRO.
-- Excluidas : SGR_CATALOGO, SGR_PERFIL, SGR_PERMISO, SGR_PERFIL_PERMISO,
--             SGR_USUARIO, SGR_USUARIO_PERFIL, SGR_SESION (catálogos,
--             seguridad y sesiones) y cualquier tabla TS* (gestión de
--             accesos). NO se tocan.
-- Alcance   : Sin DDL, sin TRUNCATE, sin MERGE. Solo DELETE físico.
--             No reinicia las secuencias de identidad (ISEQ$$_*): los
--             nuevos ID continuarán desde el último valor generado.
-- IRREVERSIBLE: el DELETE físico no se recupera tras el COMMIT. Antes de
--             ejecutar, respaldar las 22 tablas (export/CTAS) y confirmar
--             el ambiente destino.
-- Ambiente  : [ POR CONFIRMAR: ambiente destino (DEV / QA / PROD) ]
--             Este script NO debe ejecutarse en producción sin
--             autorización explícita del responsable de datos.
-- Supuestos : El catálogo NO documenta PK/FK/constraints de las tablas
--             SGR_*. El orden de borrado se INFIERE de las columnas ID_*
--             (relaciones inferidas, no confirmadas):
--               SGR_BIEN_IMPLICADO -> SGR_BAJA, SGR_BIEN, SGR_INCIDENTE,
--                                     SGR_REPOSICION
--               SGR_ATENCION       -> SGR_INCIDENTE
--               SGR_HISTORIAL_BIEN -> SGR_BIEN, SGR_AMBIENTE, SGR_INCIDENTE
--                                     (ID_TRASLADO: padre NO identificado)
--               SGR_REPOSICION     -> SGR_BAJA, SGR_BIEN (ID_NUEVO_BIEN)
--               SGR_BAJA           -> SGR_BIEN, SGR_AMBIENTE
--               SGR_COMBUSTIBLE    -> SGR_ITINERARIO, SGR_VEHICULO
--               SGR_ITINERARIO     -> SGR_VEHICULO
--               SGR_MANTENIMIENTO  -> SGR_BIEN, SGR_CENTRO, SGR_VEHICULO
--               SGR_FOTO           -> SGR_AMBIENTE, SGR_BIEN, SGR_CENTRO
--               SGR_INVENTARIO_PREVIO -> SGR_BIEN, SGR_CENTRO
--               SGR_INCIDENTE      -> SGR_AMBIENTE, SGR_BIEN, SGR_CENTRO,
--                                     SGR_MODULO
--               SGR_HECHO          -> SGR_PERIODO, SGR_SERVICIO
--               SGR_PERIODO        -> SGR_SERVICIO
--               SGR_SERVICIO       -> SGR_CENTRO
--               SGR_VEHICULO       -> SGR_CENTRO
--               SGR_BIEN           -> SGR_AMBIENTE (y a sí misma por
--                                     ID_PRINCIPAL_BIEN)
--               SGR_ELEMENTO       -> SGR_AMBIENTE, SGR_CENTRO, SGR_MODULO
--                                     (y a sí misma por ID_ELEMENTO_BASE)
--               SGR_INTERVENCION   -> SGR_AMBIENTE
--               SGR_AMBIENTE       -> SGR_MODULO
--               SGR_MODULO         -> SGR_CENTRO
--             Las columnas ID_CONDICION, ID_CATEGORIA_BIEN, ID_TIPO_*,
--             ID_TIPO_INCIDENCIA y USU_* apuntan a tablas EXCLUIDAS
--             (catálogos/usuarios): no bloquean el borrado de las hijas.
-- Riesgos   : - SGR_USUARIO_PERFIL.ID_CENTRO (tabla excluida) puede
--               referenciar SGR_CENTRO: si existe la FK, el DELETE 22
--               falla con ORA-02292. Ver prevalidación 2.4.
--             - SGR_USUARIO_PERFIL.CODIGO_VEHICULO es VARCHAR2 (referencia
--               lógica a SGR_VEHICULO.CODIGO, no FK inferible): quedaría
--               huérfana tras el borrado.
--             - Volumen: DELETE sin WHERE genera mucho UNDO/REDO, sobre
--               todo en SGR_FOTO (BLOB) y SGR_ITINERARIO (CLOB). Ver 2.5.
--             - Pueden existir triggers de DELETE no documentados en el
--               catálogo. Ver prevalidación 2.3.
--             - Full table scan inevitable (sin filtro).
-- Notas     : - Cada DELETE se separa con '/'.
--             - COMMIT y ROLLBACK permanecen comentados: activar COMMIT
--               solo tras validar la sección 4. Desactivar autocommit del
--               cliente antes de ejecutar.
--             - Si un DELETE falla (ORA-02292), hacer ROLLBACK completo,
--               revisar la salida de 2.2 y ajustar el orden.
-- Autor     : [ REEMPLAZAR: nombre del autor ]
-- Fecha     : 2026-11-23
-- =============================================================


/*
*  ░ 1. Alcance (referencia)
* ============================================================================================================================================= */

-- Las secciones 2 a 5 son: 2 prevalidación (SELECT de solo lectura),
-- 3 DELETE (22 sentencias), 4 verificación posterior y 5 COMMIT/ROLLBACK.
-- No hay binds: el DELETE es total por diseño (sin WHERE) y ninguna
-- entrada de usuario interviene.


/*
*  ░ 2. Prevalidación (SELECT de solo lectura)
* ============================================================================================================================================= */

-- 2.1 Conteos baseline por tabla: total, activos (ELIMINADO = 0 AND
--     ESTADO = 1) y eliminados lógicos (ELIMINADO = 1).
--     Guardar la salida: las 7 tablas EXCLUIDAS deben quedar idénticas
--     tras el DELETE (sección 4.2). SGR_SESION no tiene ESTADO/ELIMINADO.
SELECT 1 AS ORDEN, 'SGR_BIEN_IMPLICADO' AS TABLA, 'BORRAR' AS GRUPO,
       COUNT(*) AS TOTAL,
       COUNT(CASE WHEN bimp.ELIMINADO = 0 AND bimp.ESTADO = 1 THEN 1 END) AS ACTIVOS,
       COUNT(CASE WHEN bimp.ELIMINADO = 1 THEN 1 END) AS ELIMINADOS
FROM SGR_BIEN_IMPLICADO bimp
UNION ALL
SELECT 2, 'SGR_ATENCION', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN aten.ELIMINADO = 0 AND aten.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN aten.ELIMINADO = 1 THEN 1 END)
FROM SGR_ATENCION aten
UNION ALL
SELECT 3, 'SGR_HISTORIAL_BIEN', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN hbie.ELIMINADO = 0 AND hbie.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN hbie.ELIMINADO = 1 THEN 1 END)
FROM SGR_HISTORIAL_BIEN hbie
UNION ALL
SELECT 4, 'SGR_REPOSICION', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN repo.ELIMINADO = 0 AND repo.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN repo.ELIMINADO = 1 THEN 1 END)
FROM SGR_REPOSICION repo
UNION ALL
SELECT 5, 'SGR_BAJA', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN baja.ELIMINADO = 0 AND baja.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN baja.ELIMINADO = 1 THEN 1 END)
FROM SGR_BAJA baja
UNION ALL
SELECT 6, 'SGR_COMBUSTIBLE', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN comb.ELIMINADO = 0 AND comb.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN comb.ELIMINADO = 1 THEN 1 END)
FROM SGR_COMBUSTIBLE comb
UNION ALL
SELECT 7, 'SGR_ITINERARIO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN itin.ELIMINADO = 0 AND itin.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN itin.ELIMINADO = 1 THEN 1 END)
FROM SGR_ITINERARIO itin
UNION ALL
SELECT 8, 'SGR_MANTENIMIENTO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN mant.ELIMINADO = 0 AND mant.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN mant.ELIMINADO = 1 THEN 1 END)
FROM SGR_MANTENIMIENTO mant
UNION ALL
SELECT 9, 'SGR_FOTO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN foto.ELIMINADO = 0 AND foto.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN foto.ELIMINADO = 1 THEN 1 END)
FROM SGR_FOTO foto
UNION ALL
SELECT 10, 'SGR_INVENTARIO_PREVIO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN inpr.ELIMINADO = 0 AND inpr.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN inpr.ELIMINADO = 1 THEN 1 END)
FROM SGR_INVENTARIO_PREVIO inpr
UNION ALL
SELECT 11, 'SGR_INCIDENTE', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN inci.ELIMINADO = 0 AND inci.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN inci.ELIMINADO = 1 THEN 1 END)
FROM SGR_INCIDENTE inci
UNION ALL
SELECT 12, 'SGR_HECHO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN hech.ELIMINADO = 0 AND hech.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN hech.ELIMINADO = 1 THEN 1 END)
FROM SGR_HECHO hech
UNION ALL
SELECT 13, 'SGR_PERIODO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN peri.ELIMINADO = 0 AND peri.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN peri.ELIMINADO = 1 THEN 1 END)
FROM SGR_PERIODO peri
UNION ALL
SELECT 14, 'SGR_SERVICIO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN serv.ELIMINADO = 0 AND serv.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN serv.ELIMINADO = 1 THEN 1 END)
FROM SGR_SERVICIO serv
UNION ALL
SELECT 15, 'SGR_VEHICULO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN vehi.ELIMINADO = 0 AND vehi.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN vehi.ELIMINADO = 1 THEN 1 END)
FROM SGR_VEHICULO vehi
UNION ALL
SELECT 16, 'SGR_BIEN', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN bien.ELIMINADO = 0 AND bien.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN bien.ELIMINADO = 1 THEN 1 END)
FROM SGR_BIEN bien
UNION ALL
SELECT 17, 'SGR_ELEMENTO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN elem.ELIMINADO = 0 AND elem.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN elem.ELIMINADO = 1 THEN 1 END)
FROM SGR_ELEMENTO elem
UNION ALL
SELECT 18, 'SGR_INTERVENCION', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN inte.ELIMINADO = 0 AND inte.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN inte.ELIMINADO = 1 THEN 1 END)
FROM SGR_INTERVENCION inte
UNION ALL
SELECT 19, 'SGR_PRECIO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN prec.ELIMINADO = 0 AND prec.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN prec.ELIMINADO = 1 THEN 1 END)
FROM SGR_PRECIO prec
UNION ALL
SELECT 20, 'SGR_AMBIENTE', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN ambi.ELIMINADO = 0 AND ambi.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN ambi.ELIMINADO = 1 THEN 1 END)
FROM SGR_AMBIENTE ambi
UNION ALL
SELECT 21, 'SGR_MODULO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN modu.ELIMINADO = 0 AND modu.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN modu.ELIMINADO = 1 THEN 1 END)
FROM SGR_MODULO modu
UNION ALL
SELECT 22, 'SGR_CENTRO', 'BORRAR',
       COUNT(*),
       COUNT(CASE WHEN cent.ELIMINADO = 0 AND cent.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN cent.ELIMINADO = 1 THEN 1 END)
FROM SGR_CENTRO cent
UNION ALL
-- Control: tablas EXCLUIDAS (no se modifican)
SELECT 90, 'SGR_CATALOGO', 'EXCLUIDA',
       COUNT(*),
       COUNT(CASE WHEN cata.ELIMINADO = 0 AND cata.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN cata.ELIMINADO = 1 THEN 1 END)
FROM SGR_CATALOGO cata
UNION ALL
SELECT 91, 'SGR_PERFIL', 'EXCLUIDA',
       COUNT(*),
       COUNT(CASE WHEN perf.ELIMINADO = 0 AND perf.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN perf.ELIMINADO = 1 THEN 1 END)
FROM SGR_PERFIL perf
UNION ALL
SELECT 92, 'SGR_PERMISO', 'EXCLUIDA',
       COUNT(*),
       COUNT(CASE WHEN perm.ELIMINADO = 0 AND perm.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN perm.ELIMINADO = 1 THEN 1 END)
FROM SGR_PERMISO perm
UNION ALL
SELECT 93, 'SGR_PERFIL_PERMISO', 'EXCLUIDA',
       COUNT(*),
       COUNT(CASE WHEN pepe.ELIMINADO = 0 AND pepe.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN pepe.ELIMINADO = 1 THEN 1 END)
FROM SGR_PERFIL_PERMISO pepe
UNION ALL
SELECT 94, 'SGR_USUARIO', 'EXCLUIDA',
       COUNT(*),
       COUNT(CASE WHEN usua.ELIMINADO = 0 AND usua.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN usua.ELIMINADO = 1 THEN 1 END)
FROM SGR_USUARIO usua
UNION ALL
SELECT 95, 'SGR_USUARIO_PERFIL', 'EXCLUIDA',
       COUNT(*),
       COUNT(CASE WHEN uspe.ELIMINADO = 0 AND uspe.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN uspe.ELIMINADO = 1 THEN 1 END)
FROM SGR_USUARIO_PERFIL uspe
UNION ALL
SELECT 96, 'SGR_SESION', 'EXCLUIDA',
       COUNT(*),
       TO_NUMBER(NULL),
       TO_NUMBER(NULL)
FROM SGR_SESION sesi
ORDER BY ORDEN
/

-- 2.2 FK que apuntan a las 22 tablas a borrar (hijas -> padres), con
--     DELETE_RULE, STATUS y DEFERRABLE.
--     El catálogo NO documenta constraints de SGR_*; esta consulta de
--     diccionario (USER_CONSTRAINTS / USER_CONS_COLUMNS) es la única
--     forma de confirmar el orden inferido. Si el usuario de conexión no
--     es el propietario de las tablas, sustituir USER_* por ALL_*.
--     Interpretación:
--       - HIJA_FUERA_ALCANCE = 'SI' con DELETE_RULE = 'NO ACTION': esa
--         hija (no borrada por este script) causará ORA-02292.
--       - Entre tablas del alcance: la hija debe tener un número de orden
--         MENOR que su padre en la sección 3 (autorreferencias, p. ej.
--         SGR_BIEN.ID_PRINCIPAL_BIEN, se resuelven en un solo DELETE).
--       - STATUS = 'DISABLED' no bloquea el borrado.
SELECT
   fk.TABLE_NAME        AS TABLA_HIJA,
   cc.COLUMN_NAME       AS COLUMNA_HIJA,
   fk.CONSTRAINT_NAME   AS FK_NOMBRE,
   pk.TABLE_NAME        AS TABLA_PADRE,
   fk.DELETE_RULE       AS DELETE_RULE,
   fk.STATUS            AS STATUS,
   fk.DEFERRABLE        AS DEFERRABLE,
   fk.DEFERRED          AS DEFERRED,
   CASE
      WHEN fk.TABLE_NAME IN (
              'SGR_BIEN_IMPLICADO', 'SGR_ATENCION', 'SGR_HISTORIAL_BIEN',
              'SGR_REPOSICION', 'SGR_BAJA', 'SGR_COMBUSTIBLE',
              'SGR_ITINERARIO', 'SGR_MANTENIMIENTO', 'SGR_FOTO',
              'SGR_INVENTARIO_PREVIO', 'SGR_INCIDENTE', 'SGR_HECHO',
              'SGR_PERIODO', 'SGR_SERVICIO', 'SGR_VEHICULO', 'SGR_BIEN',
              'SGR_ELEMENTO', 'SGR_INTERVENCION', 'SGR_PRECIO',
              'SGR_AMBIENTE', 'SGR_MODULO', 'SGR_CENTRO')
      THEN 'NO'
      ELSE 'SI'
   END                  AS HIJA_FUERA_ALCANCE
FROM USER_CONSTRAINTS fk
JOIN USER_CONSTRAINTS pk
   ON pk.CONSTRAINT_NAME = fk.R_CONSTRAINT_NAME
JOIN USER_CONS_COLUMNS cc
   ON cc.CONSTRAINT_NAME = fk.CONSTRAINT_NAME
  AND cc.TABLE_NAME = fk.TABLE_NAME
WHERE fk.CONSTRAINT_TYPE = 'R'
  AND pk.TABLE_NAME IN (
         'SGR_BIEN_IMPLICADO', 'SGR_ATENCION', 'SGR_HISTORIAL_BIEN',
         'SGR_REPOSICION', 'SGR_BAJA', 'SGR_COMBUSTIBLE',
         'SGR_ITINERARIO', 'SGR_MANTENIMIENTO', 'SGR_FOTO',
         'SGR_INVENTARIO_PREVIO', 'SGR_INCIDENTE', 'SGR_HECHO',
         'SGR_PERIODO', 'SGR_SERVICIO', 'SGR_VEHICULO', 'SGR_BIEN',
         'SGR_ELEMENTO', 'SGR_INTERVENCION', 'SGR_PRECIO',
         'SGR_AMBIENTE', 'SGR_MODULO', 'SGR_CENTRO')
ORDER BY pk.TABLE_NAME, fk.TABLE_NAME, fk.CONSTRAINT_NAME, cc.POSITION
/

-- 2.3 Triggers de DELETE sobre las 22 tablas (pueden escribir auditoría,
--     bloquear el borrado o tener efectos secundarios; el catálogo no
--     los documenta). Debe revisarse cualquier fila ENABLED.
SELECT
   tr.TABLE_NAME        AS TABLA,
   tr.TRIGGER_NAME      AS TRIGGER_NOMBRE,
   tr.TRIGGER_TYPE      AS TRIGGER_TIPO,
   tr.TRIGGERING_EVENT  AS EVENTO,
   tr.STATUS            AS STATUS
FROM USER_TRIGGERS tr
WHERE tr.TABLE_NAME IN (
         'SGR_BIEN_IMPLICADO', 'SGR_ATENCION', 'SGR_HISTORIAL_BIEN',
         'SGR_REPOSICION', 'SGR_BAJA', 'SGR_COMBUSTIBLE',
         'SGR_ITINERARIO', 'SGR_MANTENIMIENTO', 'SGR_FOTO',
         'SGR_INVENTARIO_PREVIO', 'SGR_INCIDENTE', 'SGR_HECHO',
         'SGR_PERIODO', 'SGR_SERVICIO', 'SGR_VEHICULO', 'SGR_BIEN',
         'SGR_ELEMENTO', 'SGR_INTERVENCION', 'SGR_PRECIO',
         'SGR_AMBIENTE', 'SGR_MODULO', 'SGR_CENTRO')
  AND tr.TRIGGERING_EVENT LIKE '%DELETE%'
ORDER BY tr.TABLE_NAME, tr.TRIGGER_NAME
/

-- 2.4 SGR_USUARIO_PERFIL (tabla EXCLUIDA) con alcance por centro o por
--     vehículo. ADVERTENCIA: si existe una FK
--     SGR_USUARIO_PERFIL.ID_CENTRO -> SGR_CENTRO, estas filas harán fallar
--     el DELETE 22 (SGR_CENTRO) con ORA-02292. Resolverlo ANTES de
--     ejecutar la sección 3 (decisión del solicitante: no se borra ni se
--     modifica esa tabla desde este script).
--     CODIGO_VEHICULO es una referencia lógica (VARCHAR2) a
--     SGR_VEHICULO.CODIGO (inferida): quedará huérfana tras el borrado.
SELECT
   uspe.ID              AS ID_USUARIO_PERFIL,
   uspe.ID_USUARIO      AS ID_USUARIO,
   uspe.ID_PERFIL       AS ID_PERFIL,
   uspe.ALCANCE         AS ALCANCE,
   uspe.ID_CENTRO       AS ID_CENTRO,
   uspe.CODIGO_VEHICULO AS CODIGO_VEHICULO,
   uspe.ESTADO          AS ESTADO,
   uspe.ELIMINADO       AS ELIMINADO
FROM SGR_USUARIO_PERFIL uspe
WHERE uspe.ID_CENTRO IS NOT NULL
   OR uspe.CODIGO_VEHICULO IS NOT NULL
ORDER BY uspe.ID_USUARIO, uspe.ID
/

-- 2.4.1 Resumen del riesgo ORA-02292 / huérfanos por SGR_USUARIO_PERFIL.
SELECT
   COUNT(CASE WHEN uspe.ID_CENTRO IS NOT NULL THEN 1 END)       AS CON_ID_CENTRO,
   COUNT(CASE WHEN uspe.CODIGO_VEHICULO IS NOT NULL THEN 1 END) AS CON_CODIGO_VEHICULO,
   COUNT(CASE WHEN EXISTS (
                 SELECT 1 FROM SGR_CENTRO cent
                 WHERE cent.ID = uspe.ID_CENTRO)
              THEN 1 END)                                       AS ID_CENTRO_EXISTENTE_EN_SGR_CENTRO,
   COUNT(CASE WHEN EXISTS (
                 SELECT 1 FROM SGR_VEHICULO vehi
                 WHERE vehi.CODIGO = uspe.CODIGO_VEHICULO)
              THEN 1 END)                                       AS CODIGO_VEHICULO_EXISTENTE
FROM SGR_USUARIO_PERFIL uspe
/

-- 2.5 Volumen LOB a eliminar (estimación de UNDO/REDO y tiempo).
--     SGR_FOTO.CONTENIDO (BLOB, bytes) y SGR_ITINERARIO.DESTINOS /
--     GEOMETRIA_RUTA (CLOB, caracteres).
SELECT
   'SGR_FOTO.CONTENIDO' AS COLUMNA_LOB,
   COUNT(foto.CONTENIDO) AS FILAS_CON_LOB,
   NVL(SUM(DBMS_LOB.GETLENGTH(foto.CONTENIDO)), 0) AS TOTAL_BYTES,
   ROUND(NVL(SUM(DBMS_LOB.GETLENGTH(foto.CONTENIDO)), 0) / 1048576, 2) AS TOTAL_MB
FROM SGR_FOTO foto
UNION ALL
SELECT
   'SGR_ITINERARIO.DESTINOS',
   COUNT(itin.DESTINOS),
   NVL(SUM(DBMS_LOB.GETLENGTH(itin.DESTINOS)), 0),
   ROUND(NVL(SUM(DBMS_LOB.GETLENGTH(itin.DESTINOS)), 0) / 1048576, 2)
FROM SGR_ITINERARIO itin
UNION ALL
SELECT
   'SGR_ITINERARIO.GEOMETRIA_RUTA',
   COUNT(itin.GEOMETRIA_RUTA),
   NVL(SUM(DBMS_LOB.GETLENGTH(itin.GEOMETRIA_RUTA)), 0),
   ROUND(NVL(SUM(DBMS_LOB.GETLENGTH(itin.GEOMETRIA_RUTA)), 0) / 1048576, 2)
FROM SGR_ITINERARIO itin
/


/*
*  ░ 3. DELETE físico (22 tablas, hijos -> padres, sin WHERE)
*     ¡DESTRUCTIVO E IRREVERSIBLE TRAS COMMIT! Ejecutar solo con la
*     sección 2 revisada y el ambiente destino confirmado.
* ============================================================================================================================================= */

-- 1. Bienes implicados en incidentes, bajas y reposiciones
DELETE FROM SGR_BIEN_IMPLICADO bimp
/

-- 2. Atenciones de incidentes
DELETE FROM SGR_ATENCION aten
/

-- 3. Historial de bienes
DELETE FROM SGR_HISTORIAL_BIEN hbie
/

-- 4. Reposiciones
DELETE FROM SGR_REPOSICION repo
/

-- 5. Bajas
DELETE FROM SGR_BAJA baja
/

-- 6. Combustible
DELETE FROM SGR_COMBUSTIBLE comb
/

-- 7. Itinerarios (incluye CLOB DESTINOS y GEOMETRIA_RUTA)
DELETE FROM SGR_ITINERARIO itin
/

-- 8. Mantenimientos
DELETE FROM SGR_MANTENIMIENTO mant
/

-- 9. Fotos (incluye BLOB CONTENIDO)
DELETE FROM SGR_FOTO foto
/

-- 10. Inventario previo
DELETE FROM SGR_INVENTARIO_PREVIO inpr
/

-- 11. Incidentes
DELETE FROM SGR_INCIDENTE inci
/

-- 12. Hechos de servicios
DELETE FROM SGR_HECHO hech
/

-- 13. Periodos de servicios
DELETE FROM SGR_PERIODO peri
/

-- 14. Servicios
DELETE FROM SGR_SERVICIO serv
/

-- 15. Vehiculos
DELETE FROM SGR_VEHICULO vehi
/

-- 16. Bienes (autorreferencia ID_PRINCIPAL_BIEN: un solo DELETE total)
DELETE FROM SGR_BIEN bien
/

-- 17. Elementos (autorreferencia ID_ELEMENTO_BASE: un solo DELETE total)
DELETE FROM SGR_ELEMENTO elem
/

-- 18. Intervenciones
DELETE FROM SGR_INTERVENCION inte
/

-- 19. Precios
DELETE FROM SGR_PRECIO prec
/

-- 20. Ambientes
DELETE FROM SGR_AMBIENTE ambi
/

-- 21. Modulos
DELETE FROM SGR_MODULO modu
/

DELETE FROM SGR_USUARIO_PERFIL
/

-- 22. Centros (riesgo ORA-02292 por SGR_USUARIO_PERFIL.ID_CENTRO; ver 2.4)
DELETE FROM SGR_CENTRO cent
/

-- ! COMMIT; -- Activar solo tras validar la sección 4

/*
*  ░ 4. Verificación posterior (SELECT de solo lectura, ANTES del COMMIT)
* ============================================================================================================================================= */

-- 4.1 Las 22 tablas deben quedar en 0 filas (RESULTADO = 'OK').
SELECT 1 AS ORDEN, 'SGR_BIEN_IMPLICADO' AS TABLA, COUNT(*) AS TOTAL,
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END AS RESULTADO
FROM SGR_BIEN_IMPLICADO bimp
UNION ALL
SELECT 2, 'SGR_ATENCION', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_ATENCION aten
UNION ALL
SELECT 3, 'SGR_HISTORIAL_BIEN', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_HISTORIAL_BIEN hbie
UNION ALL
SELECT 4, 'SGR_REPOSICION', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_REPOSICION repo
UNION ALL
SELECT 5, 'SGR_BAJA', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_BAJA baja
UNION ALL
SELECT 6, 'SGR_COMBUSTIBLE', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_COMBUSTIBLE comb
UNION ALL
SELECT 7, 'SGR_ITINERARIO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_ITINERARIO itin
UNION ALL
SELECT 8, 'SGR_MANTENIMIENTO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_MANTENIMIENTO mant
UNION ALL
SELECT 9, 'SGR_FOTO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_FOTO foto
UNION ALL
SELECT 10, 'SGR_INVENTARIO_PREVIO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_INVENTARIO_PREVIO inpr
UNION ALL
SELECT 11, 'SGR_INCIDENTE', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_INCIDENTE inci
UNION ALL
SELECT 12, 'SGR_HECHO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_HECHO hech
UNION ALL
SELECT 13, 'SGR_PERIODO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_PERIODO peri
UNION ALL
SELECT 14, 'SGR_SERVICIO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_SERVICIO serv
UNION ALL
SELECT 15, 'SGR_VEHICULO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_VEHICULO vehi
UNION ALL
SELECT 16, 'SGR_BIEN', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_BIEN bien
UNION ALL
SELECT 17, 'SGR_ELEMENTO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_ELEMENTO elem
UNION ALL
SELECT 18, 'SGR_INTERVENCION', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_INTERVENCION inte
UNION ALL
SELECT 19, 'SGR_PRECIO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_PRECIO prec
UNION ALL
SELECT 20, 'SGR_AMBIENTE', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_AMBIENTE ambi
UNION ALL
SELECT 21, 'SGR_MODULO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_MODULO modu
UNION ALL
SELECT 22, 'SGR_CENTRO', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'OK' ELSE 'FALLA' END
FROM SGR_CENTRO cent
ORDER BY ORDEN
/

-- 4.2 Las 7 tablas EXCLUIDAS deben coincidir con el baseline de 2.1
--     (grupo EXCLUIDA: mismos TOTAL, ACTIVOS y ELIMINADOS).
SELECT 90 AS ORDEN, 'SGR_CATALOGO' AS TABLA,
       COUNT(*) AS TOTAL,
       COUNT(CASE WHEN cata.ELIMINADO = 0 AND cata.ESTADO = 1 THEN 1 END) AS ACTIVOS,
       COUNT(CASE WHEN cata.ELIMINADO = 1 THEN 1 END) AS ELIMINADOS
FROM SGR_CATALOGO cata
UNION ALL
SELECT 91, 'SGR_PERFIL',
       COUNT(*),
       COUNT(CASE WHEN perf.ELIMINADO = 0 AND perf.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN perf.ELIMINADO = 1 THEN 1 END)
FROM SGR_PERFIL perf
UNION ALL
SELECT 92, 'SGR_PERMISO',
       COUNT(*),
       COUNT(CASE WHEN perm.ELIMINADO = 0 AND perm.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN perm.ELIMINADO = 1 THEN 1 END)
FROM SGR_PERMISO perm
UNION ALL
SELECT 93, 'SGR_PERFIL_PERMISO',
       COUNT(*),
       COUNT(CASE WHEN pepe.ELIMINADO = 0 AND pepe.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN pepe.ELIMINADO = 1 THEN 1 END)
FROM SGR_PERFIL_PERMISO pepe
UNION ALL
SELECT 94, 'SGR_USUARIO',
       COUNT(*),
       COUNT(CASE WHEN usua.ELIMINADO = 0 AND usua.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN usua.ELIMINADO = 1 THEN 1 END)
FROM SGR_USUARIO usua
UNION ALL
SELECT 95, 'SGR_USUARIO_PERFIL',
       COUNT(*),
       COUNT(CASE WHEN uspe.ELIMINADO = 0 AND uspe.ESTADO = 1 THEN 1 END),
       COUNT(CASE WHEN uspe.ELIMINADO = 1 THEN 1 END)
FROM SGR_USUARIO_PERFIL uspe
UNION ALL
SELECT 96, 'SGR_SESION',
       COUNT(*),
       TO_NUMBER(NULL),
       TO_NUMBER(NULL)
FROM SGR_SESION sesi
ORDER BY ORDEN
/


/*
*  ░ 5. Confirmación o reversa (comentados a propósito)
* ============================================================================================================================================= */

-- ! COMMIT;
-- ? ROLLBACK;
