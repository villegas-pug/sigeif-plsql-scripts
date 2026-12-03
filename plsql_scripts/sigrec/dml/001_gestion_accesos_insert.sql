-- =============================================================
-- Archivo   : sigrec/dml/001_gestion_accesos_insert.sql
-- Propósito : Dar de alta el sistema SIGREC en la gestión de accesos:
--             1 sistema (TSSISTEMA), 1 módulo (TSMODULO), 1 perfil
--             'EQUIPO CENTRAL' (TSPERFIL), 12 opciones de menú (TSOPCION:
--             10 rutas + 2 grupos '#') y 12 accesos (TSACCESO), uno
--             por opción, incluidos los 2 grupos.
--             Opciones: Inicio, Gestión de centros, Incidencias bajas y
--             reposiciones, Necesidades y presupuesto (grupo: Necesidades,
--             Inventario para planificación), Servicios básicos y pagos,
--             Movilidad (grupo: Vehículos, Itinerarios, Combustible),
--             Manual de usuario.
-- Requiere  : Tablas TSSISTEMA, TSMODULO, TSPERFIL, TSOPCION, TSACCESO;
--             secuencia TSSISTEMA_SEQ (usada en dcl_gestion_accesos.sql;
--             NO documentada en el catálogo); triggers BEFORE INSERT que
--             asignan IDOPCION e IDACCESO (según dcl_gestion_accesos.sql;
--             NO documentados en el catálogo); sistema padre IDSISTEMA = 8.
-- Guía      : plsql_scripts/dcl_gestion_accesos.sql (columnas y RETURNING);
--             punche/dml/014_catalogos_parentesco_insert.sql (secciones).
-- Notas     : - IDMODULO e IDPERFIL: se envía MAX + 1, pero TSPERFIL tiene un
--               trigger que asigna su propio ID (ORA-02291 en ACCPERFIL);
--               se recupera el ID real con RETURNING ... INTO.
--               ADVERTENCIA de concurrencia: dos sesiones simultáneas
--               podrían obtener el mismo MAX + 1; ejecutar sin otros
--               procesos de alta de módulos/perfiles en paralelo.
--             - No se referencian secuencias para IDOPCION/IDACCESO.
--             - La ruta 'precios' NO se registra (decisión del solicitante).
--             - El bloque aplica ROLLBACK ante error; no ejecuta COMMIT.
--             - COMMIT y ROLLBACK permanecen comentados: activarlos solo
--               tras validar la sección 3.
--             - Secciones 5 y 6: ajustes posteriores al alta (renombrado de
--               menú y baja lógica de 'Necesidades y presupuesto' con sus
--               submenús). Tras la sección 6 quedan 3 opciones y 3 accesos
--               inactivos; los conteos 12/12 de las secciones 2-3 aplican
--               solo inmediatamente después del alta.
--             - Sección 7: actualización de SISURL del sistema SIGREC ya dado
--               de alta (el INSERT de la sección 2.1 no se modifica).
-- Autor     : [ REEMPLAZAR: nombre del autor ]
-- Fecha     : 2026-11-23
-- =============================================================


/*
*  ░ 1. Prevalidación (SELECT de solo lectura)
* ============================================================================================================================================= */

-- 1.1 El sistema SIGREC NO debe existir (debe devolver 0 filas).
--     Bind: :p_sisabreviatura = 'SIGREC'
SELECT
   sis.IDSISTEMA,
   sis.SISABREVIATURA,
   sis.SISNOMBRE,
   sis.SISESTADO
FROM TSSISTEMA sis
WHERE sis.SISABREVIATURA = :p_sisabreviatura
/

-- 1.2 El sistema padre debe existir (debe devolver 1 fila).
--     Bind: :p_sis_padre = 8
SELECT
   sis.IDSISTEMA,
   sis.SISABREVIATURA,
   sis.SISNOMBRE,
   sis.SISESTADO
FROM TSSISTEMA sis
WHERE sis.IDSISTEMA = 8
/

-- 1.3 El perfil 'EQUIPO CENTRAL' NO debe existir (debe devolver 0 filas).
--     Bind: :p_pefnombre = 'EQUIPO CENTRAL'
SELECT
   pef.IDPERFIL,
   pef.PEFNOMBRE,
   pef.PEFMODULO,
   pef.PEFESTADO
FROM TSPERFIL pef
WHERE UPPER(TRIM(pef.PEFNOMBRE)) = 'EQUIPO CENTRAL'
/

-- 1.4 Las opciones con los enlaces del alta NO deben existir en un módulo
--     SIGREC (debe devolver 0 filas). Binds: :p_enlace_1 .. :p_enlace_10
--     = 'inicio', 'centros', 'incidencias', 'necesidades',
--       'necesidades/inventario', 'servicios', 'movilidad/vehiculos',
--       'movilidad/itinerarios', 'movilidad/combustible', 'manual'
SELECT
   opc.IDOPCION,
   opc.OPCDESCRIPCION,
   opc.OPCMODULO,
   opc.OPCENLACE
FROM TSOPCION opc
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = opc.OPCMODULO
WHERE mdu.MODNOMBRE = :p_modnombre
   AND opc.OPCENLACE IN (
      :p_enlace_1, :p_enlace_2, :p_enlace_3, :p_enlace_4, :p_enlace_5,
      :p_enlace_6, :p_enlace_7, :p_enlace_8, :p_enlace_9, :p_enlace_10
   )
/

-- 1.5 Referencia de IDs actuales (el bloque calcula MAX + 1).
SELECT
   (SELECT MAX(mdu.IDMODULO) FROM TSMODULO mdu) AS MAX_IDMODULO,
   (SELECT MAX(pef.IDPERFIL) FROM TSPERFIL pef) AS MAX_IDPERFIL
FROM DUAL
/


/*
*  ░ 2. Alta: sistema, módulo, perfil, opciones y accesos (bloque PL/SQL único)
INSERT INTO TSSISTEMA* ============================================================================================================================================= */

SET SERVEROUTPUT ON
/

DECLARE
   -- Constantes de negocio
   c_sisabreviatura   CONSTANT TSSISTEMA.SISABREVIATURA%TYPE := 'SIGREC';
   c_sis_padre        CONSTANT TSSISTEMA.SIS_PADRE%TYPE      := 8;
   c_pefnombre        CONSTANT TSPERFIL.PEFNOMBRE%TYPE       := 'EQUIPO CENTRAL';
   c_usu_sistema      CONSTANT TSSISTEMA.SISUSUREGISTRA%TYPE := 7496;
   c_usu_registra     CONSTANT TSOPCION.OPCUSUREGISTRA%TYPE  := 1;

   -- IDs generados / calculados
   v_id_sistema       TSSISTEMA.IDSISTEMA%TYPE;
   v_id_modulo        TSMODULO.IDMODULO%TYPE;
   v_id_perfil        TSPERFIL.IDPERFIL%TYPE;
   v_id_opcion        TSOPCION.IDOPCION%TYPE;
   v_id_acceso        TSACCESO.IDACCESO%TYPE;

   -- IDs de los grupos (padres de nivel 2)
   v_id_grupo_nec     TSOPCION.IDOPCION%TYPE;
   v_id_grupo_mov     TSOPCION.IDOPCION%TYPE;

   -- Contadores y errores
   v_count            NUMBER;
   v_total_opciones   NUMBER := 0;
   v_total_accesos    NUMBER := 0;
   v_error_code       NUMBER;
   v_error_message    VARCHAR2(4000);

   -- Inserta una opción y su acceso para el perfil nuevo; devuelve IDOPCION
   PROCEDURE prc_alta_opcion (
      p_descripcion   IN  TSOPCION.OPCDESCRIPCION%TYPE,
      p_enlace        IN  TSOPCION.OPCENLACE%TYPE,
      p_nivel         IN  TSOPCION.OPCNIVEL%TYPE,
      p_tipo_enlace   IN  TSOPCION.OPTTIPOENLACE%TYPE,
      p_padre         IN  TSOPCION.OPCPADRE%TYPE,
      p_orden         IN  TSOPCION.OPCORDEN%TYPE,
      p_imagen        IN  TSOPCION.OPCIMAGEN%TYPE,
      p_id_opcion_out OUT TSOPCION.IDOPCION%TYPE
   )
   IS
   BEGIN
      INSERT INTO TSOPCION (
         OPCDESCRIPCION,
         OPCMODULO,
         OPCENLACE,
         OPCDESTINO,
         OPCNIVEL,
         OPTTIPOENLACE,
         OPCPADRE,
         OPCORDEN,
         OPCIMAGEN,
         OPCESTADO,
         OPCUSUREGISTRA,
         OPCFECHAREGISTRA
      ) VALUES (
         p_descripcion,   -- OPCDESCRIPCION
         v_id_modulo,     -- OPCMODULO
         p_enlace,        -- OPCENLACE
         1,               -- OPCDESTINO
         p_nivel,         -- OPCNIVEL
         p_tipo_enlace,   -- OPTTIPOENLACE (1=ruta, 3=grupo)
         p_padre,         -- OPCPADRE (NULL en nivel 1)
         p_orden,         -- OPCORDEN
         p_imagen,        -- OPCIMAGEN
         1,               -- OPCESTADO
         c_usu_registra,  -- OPCUSUREGISTRA
         SYSDATE          -- OPCFECHAREGISTRA
      )
      RETURNING IDOPCION INTO p_id_opcion_out;

      v_total_opciones := v_total_opciones + 1;

      INSERT INTO TSACCESO (
         ACCOPCION,
         ACCPERFIL,
         ACCESTADO,
         ACCUSUREGISTRA,
         ACCFECHAREGISTRA
      ) VALUES (
         p_id_opcion_out, -- ACCOPCION
         v_id_perfil,     -- ACCPERFIL
         1,               -- ACCESTADO
         c_usu_registra,  -- ACCUSUREGISTRA
         SYSDATE          -- ACCFECHAREGISTRA
      )
      RETURNING IDACCESO INTO v_id_acceso;

      v_total_accesos := v_total_accesos + 1;

      DBMS_OUTPUT.PUT_LINE(
         'TSOPCION IDOPCION = ' || p_id_opcion_out
         || ' | TSACCESO IDACCESO = ' || v_id_acceso
         || ' | ' || p_descripcion
      );
   END prc_alta_opcion;
BEGIN
   -- 2.0 Validaciones previas dentro del bloque (defensa ante prevalidación omitida)
   SELECT COUNT(*) INTO v_count
   FROM TSSISTEMA sis
   WHERE sis.SISABREVIATURA = c_sisabreviatura;

   IF v_count > 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'Ya existe un sistema con SISABREVIATURA = ' || c_sisabreviatura);
   END IF;

   SELECT COUNT(*) INTO v_count
   FROM TSSISTEMA sis
   WHERE sis.IDSISTEMA = c_sis_padre;

   IF v_count = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, 'No existe el sistema padre IDSISTEMA = ' || c_sis_padre);
   END IF;

   -- 2.1 TSSISTEMA
   INSERT INTO TSSISTEMA (
      IDSISTEMA,
      SISNOMBRE,
      SISURL,
      SISABREVIATURA,
      SISESTADO,
      SISUSUREGISTRA,
      SISFECREGISTRA,
      SISVERSION,
      SIS_MIGRADO,
      SIS_FEC_INICIO,
      SIS_PADRE,
      SIS_ORDEN,
      SIS_ICONO
   ) VALUES (
      TSSISTEMA_SEQ.NEXTVAL, -- IDSISTEMA (secuencia)
      'SISTEMA INTEGRADO DE GESTIÓN DE RECURSOS DE CENTROS (SIGREC)', -- SISNOMBRE
      -- 'https://srvapp03.inabif.gob.pe/sigrec/#/inicio', -- SISURL
      'http://10.101.0.36:9000/sigrec/#/inicio', -- SISURL
      c_sisabreviatura,      -- SISABREVIATURA
      5,                     -- SISESTADO
      c_usu_sistema,         -- SISUSUREGISTRA
      SYSDATE,               -- SISFECREGISTRA
      '1.0',                 -- SISVERSION
      0,                     -- SIS_MIGRADO
      SYSDATE,               -- SIS_FEC_INICIO
      c_sis_padre,           -- SIS_PADRE
      23,                    -- SIS_ORDEN
      'home_work'            -- SIS_ICONO
   )
   RETURNING IDSISTEMA INTO v_id_sistema;

   DBMS_OUTPUT.PUT_LINE('TSSISTEMA IDSISTEMA = ' || v_id_sistema);

   -- 2.2 TSMODULO (IDMODULO = MAX + 1; ver advertencia de concurrencia en la cabecera)
   SELECT NVL(MAX(mdu.IDMODULO), 0) + 1 INTO v_id_modulo
   FROM TSMODULO mdu;

   INSERT INTO TSMODULO (
      IDMODULO,
      MODNOMBRE,
      MODSISTEMA,
      MODESTADO,
      MODUSUREGISTRA,
      MODFECREGISTRA,
      MOD_ORDEN,
      MOD_FLG_MENU_ABIERTO_DEFECTO
   ) VALUES (
      v_id_modulo,      -- IDMODULO
      'SIGREC',         -- MODNOMBRE
      v_id_sistema,     -- MODSISTEMA
      1,                -- MODESTADO
      c_usu_registra,   -- MODUSUREGISTRA
      SYSDATE,          -- MODFECREGISTRA
      1,                -- MOD_ORDEN
      0                 -- MOD_FLG_MENU_ABIERTO_DEFECTO
   )
   -- Un trigger BEFORE INSERT puede reemplazar IDMODULO: se toma el valor real
   RETURNING IDMODULO INTO v_id_modulo;

   DBMS_OUTPUT.PUT_LINE('TSMODULO IDMODULO = ' || v_id_modulo);

   -- 2.3 TSPERFIL (IDPERFIL = MAX + 1; ver advertencia de concurrencia en la cabecera)
   SELECT NVL(MAX(pef.IDPERFIL), 0) + 1 INTO v_id_perfil
   FROM TSPERFIL pef;

   INSERT INTO TSPERFIL (
      IDPERFIL,
      PEFNOMBRE,
      PEFMODULO,
      PEFESTADO,
      PEFUSUREGISTRA,
      PEFFECREGISTRA,
      PEFORDEN
   ) VALUES (
      v_id_perfil,      -- IDPERFIL
      c_pefnombre,      -- PEFNOMBRE
      v_id_modulo,      -- PEFMODULO
      1,                -- PEFESTADO
      c_usu_registra,   -- PEFUSUREGISTRA
      SYSDATE,          -- PEFFECREGISTRA
      1                 -- PEFORDEN
   )
   -- Un trigger BEFORE INSERT reemplaza IDPERFIL (ORA-02291 en TSACCESO.ACCPERFIL):
   -- se toma el valor real asignado
   RETURNING IDPERFIL INTO v_id_perfil;

   DBMS_OUTPUT.PUT_LINE('TSPERFIL IDPERFIL = ' || v_id_perfil);

   -- 2.4 TSOPCION + TSACCESO (IDOPCION/IDACCESO asignados por triggers; capturados con RETURNING)
   --     Parámetros: descripción, enlace, nivel, tipo enlace, padre, orden, icono, OUT id

   -- 1. Inicio
   prc_alta_opcion('Inicio', 'inicio', 1, 1, NULL, 1, 'home', v_id_opcion);

   -- 2. Gestión de centros
   prc_alta_opcion('Gestión de centros', 'centros', 1, 1, NULL, 2, 'home_work', v_id_opcion);

   -- 3. Incidencias, bajas y reposiciones
   prc_alta_opcion('Incidencias, bajas y reposiciones', 'incidencias', 1, 1, NULL, 3, 'history', v_id_opcion);

   -- 4. Necesidades y presupuesto (grupo)
   prc_alta_opcion('Necesidades y presupuesto', '#', 1, 3, NULL, 4, 'request_quote', v_id_grupo_nec);
   prc_alta_opcion('Necesidades', 'necesidades', 2, 1, v_id_grupo_nec, 1, 'assignment', v_id_opcion);
   prc_alta_opcion('Inventario para planificación', 'necesidades/inventario', 2, 1, v_id_grupo_nec, 2, 'inventory_2', v_id_opcion);

   -- 5. Servicios básicos y pagos
   prc_alta_opcion('Servicios básicos y pagos', 'servicios', 1, 1, NULL, 5, 'receipt_long', v_id_opcion);

   -- 6. Movilidad (grupo)
   prc_alta_opcion('Movilidad', '#', 1, 3, NULL, 6, 'directions_car', v_id_grupo_mov);
   prc_alta_opcion('Vehículos', 'movilidad/vehiculos', 2, 1, v_id_grupo_mov, 1, 'directions_car', v_id_opcion);
   prc_alta_opcion('Itinerarios', 'movilidad/itinerarios', 2, 1, v_id_grupo_mov, 2, 'route', v_id_opcion);
   prc_alta_opcion('Combustible', 'movilidad/combustible', 2, 1, v_id_grupo_mov, 3, 'local_gas_station', v_id_opcion);

   -- 7. Manual de usuario
   prc_alta_opcion('Manual de usuario', 'manual', 1, 1, NULL, 7, 'video_library', v_id_opcion);

   -- 2.5 Control de conteos esperados
   IF v_total_opciones <> 12 OR v_total_accesos <> 12 THEN
      RAISE_APPLICATION_ERROR(
         -20003,
         'Conteo inesperado. Opciones = ' || v_total_opciones || ', accesos = ' || v_total_accesos
      );
   END IF;

   DBMS_OUTPUT.PUT_LINE('===========================================================');
   DBMS_OUTPUT.PUT_LINE('RESUMEN ALTA SIGREC (SIN COMMIT)');
   DBMS_OUTPUT.PUT_LINE('  IDSISTEMA = ' || v_id_sistema);
   DBMS_OUTPUT.PUT_LINE('  IDMODULO  = ' || v_id_modulo);
   DBMS_OUTPUT.PUT_LINE('  IDPERFIL  = ' || v_id_perfil);
   DBMS_OUTPUT.PUT_LINE('  OPCIONES  = ' || v_total_opciones);
   DBMS_OUTPUT.PUT_LINE('  ACCESOS   = ' || v_total_accesos);
   DBMS_OUTPUT.PUT_LINE('Pendiente: validar sección 3 y ejecutar COMMIT; o ROLLBACK;');

EXCEPTION
   WHEN OTHERS THEN
      v_error_code    := SQLCODE;
      v_error_message := SQLERRM;
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('ERROR: ' || v_error_code || ' - ' || v_error_message);
      RAISE_APPLICATION_ERROR(
         -20997,
         'Alta SIGREC falló. ROLLBACK aplicado. Error [' || v_error_code || ']: ' || v_error_message
      );
END;
/


/*
*  ░ 3. Verificación post-alta (SELECT de solo lectura)
* ============================================================================================================================================= */

-- 3.1 Jerarquía completa sistema -> módulo -> perfil -> opción -> acceso
--     (debe devolver 12 filas). Bind: :p_sisabreviatura = 'SIGREC'
SELECT
   sis.IDSISTEMA        AS ID_SISTEMA,
   sis.SISABREVIATURA   AS SISTEMA,
   mdu.IDMODULO         AS ID_MODULO,
   pef.IDPERFIL         AS ID_PERFIL,
   pef.PEFNOMBRE        AS PERFIL,
   opc.IDOPCION         AS ID_OPCION,
   opc.OPCNIVEL         AS NIVEL,
   opc.OPCPADRE         AS ID_PADRE,
   opc.OPCORDEN         AS ORDEN,
   opc.OPCDESCRIPCION   AS DESCRIPCION,
   opc.OPCENLACE        AS ENLACE,
   opc.OPCIMAGEN        AS ICONO,
   opc.OPTTIPOENLACE    AS TIPO_ENLACE,
   acc.IDACCESO         AS ID_ACCESO,
   acc.ACCESTADO        AS ESTADO_ACCESO
FROM TSSISTEMA sis
   INNER JOIN TSMODULO mdu ON mdu.MODSISTEMA = sis.IDSISTEMA
   INNER JOIN TSPERFIL pef ON pef.PEFMODULO  = mdu.IDMODULO
   INNER JOIN TSOPCION opc ON opc.OPCMODULO  = mdu.IDMODULO
   INNER JOIN TSACCESO acc ON acc.ACCOPCION  = opc.IDOPCION
                          AND acc.ACCPERFIL  = pef.IDPERFIL
WHERE sis.SISABREVIATURA = 'SIGREC'
ORDER BY opc.OPCNIVEL, NVL(opc.OPCPADRE, opc.IDOPCION), opc.OPCORDEN
/

-- 3.2 Conteos esperados: sistema 1, módulo 1, perfil 1, opciones 12, accesos 12
SELECT 'SISTEMA' AS ENTIDAD, COUNT(*) AS TOTAL, 1 AS ESPERADO
FROM TSSISTEMA sis
WHERE sis.SISABREVIATURA = 'SIGREC'
UNION ALL
SELECT 'MODULO', COUNT(*), 1
FROM TSMODULO mdu
   INNER JOIN TSSISTEMA sis ON sis.IDSISTEMA = mdu.MODSISTEMA
WHERE sis.SISABREVIATURA = 'SIGREC'
UNION ALL
SELECT 'PERFIL', COUNT(*), 1
FROM TSPERFIL pef
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = pef.PEFMODULO
   INNER JOIN TSSISTEMA sis ON sis.IDSISTEMA = mdu.MODSISTEMA
WHERE sis.SISABREVIATURA = 'SIGREC'
UNION ALL
SELECT 'OPCION', COUNT(*), 12
FROM TSOPCION opc
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = opc.OPCMODULO
   INNER JOIN TSSISTEMA sis ON sis.IDSISTEMA = mdu.MODSISTEMA
WHERE sis.SISABREVIATURA = 'SIGREC'
UNION ALL
SELECT 'ACCESO', COUNT(*), 12
FROM TSACCESO acc
   INNER JOIN TSOPCION opc ON opc.IDOPCION = acc.ACCOPCION
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = opc.OPCMODULO
   INNER JOIN TSSISTEMA sis ON sis.IDSISTEMA = mdu.MODSISTEMA
WHERE sis.SISABREVIATURA = 'SIGREC'
/

-- 3.3 Duplicados de acceso por opción/perfil (debe devolver 0 filas)
SELECT
   acc.ACCOPCION   AS ID_OPCION,
   acc.ACCPERFIL   AS ID_PERFIL,
   COUNT(*)        AS VECES
FROM TSACCESO acc
   INNER JOIN TSOPCION opc ON opc.IDOPCION = acc.ACCOPCION
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = opc.OPCMODULO
   INNER JOIN TSSISTEMA sis ON sis.IDSISTEMA = mdu.MODSISTEMA
WHERE sis.SISABREVIATURA = 'SIGREC'
GROUP BY acc.ACCOPCION, acc.ACCPERFIL
HAVING COUNT(*) > 1
/

-- 3.4 Duplicados de opción por módulo/padre/descripción (debe devolver 0 filas)
SELECT
   opc.OPCMODULO       AS ID_MODULO,
   opc.OPCPADRE        AS ID_PADRE,
   opc.OPCDESCRIPCION  AS DESCRIPCION,
   COUNT(*)            AS VECES
FROM TSOPCION opc
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = opc.OPCMODULO
   INNER JOIN TSSISTEMA sis ON sis.IDSISTEMA = mdu.MODSISTEMA
WHERE sis.SISABREVIATURA = 'SIGREC'
GROUP BY opc.OPCMODULO, opc.OPCPADRE, opc.OPCDESCRIPCION
HAVING COUNT(*) > 1
/


/*
*  ░ 4. Confirmación o reversión de la transacción
* ============================================================================================================================================= */

-- ! COMMIT;
-- ? ROLLBACK;


/*
*  ░ 5. Renombrado del menú de incidencias (ajuste posterior al alta)
* ============================================================================================================================================= */

-- 5.1 Prevalidación: la opción debe existir con el nombre anterior (debe devolver 1 fila).
--     Binds: :p_modnombre = 'SIGREC', :p_enlace = 'incidencias',
--            :p_descripcion_anterior = 'Incidencias, bajas y reposiciones'
SELECT
   opc.IDOPCION,
   opc.OPCDESCRIPCION,
   opc.OPCENLACE,
   opc.OPCESTADO
FROM TSOPCION opc
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = opc.OPCMODULO
WHERE mdu.MODNOMBRE = 'SIGREC'
   AND opc.OPCENLACE = 'incidencias'
   AND opc.OPCDESCRIPCION = 'Incidencias, bajas y reposiciones'
/

-- 5.2 Renombrado. Debe afectar 1 fila; si afecta otra cantidad, ejecutar ROLLBACK.
--     Bind adicional: :p_descripcion_nueva = 'Consultar Incidencias, bajas y reposiciones'
UPDATE TSOPCION opc
   SET opc.OPCDESCRIPCION    = 'Consultar Incidencias, bajas y reposiciones',
       opc.OPCUSUACTUALIZA   = 1,         -- usuario de auditoría (c_usu_registra del alta)
       opc.OPCFECHAACTUALIZA = SYSDATE
WHERE opc.OPCMODULO IN (
         SELECT mdu.IDMODULO
         FROM TSMODULO mdu
         WHERE mdu.MODNOMBRE = 'SIGREC'
      )
   AND opc.OPCENLACE = 'incidencias'
   AND opc.OPCDESCRIPCION = 'Incidencias, bajas y reposiciones'
/

-- 5.3 Verificación (debe devolver 1 fila, con el nombre nuevo; 0 filas con el anterior).
SELECT
   opc.IDOPCION,
   opc.OPCDESCRIPCION,
   opc.OPCENLACE,
   opc.OPCUSUACTUALIZA,
   opc.OPCFECHAACTUALIZA
FROM TSOPCION opc
   INNER JOIN TSMODULO mdu ON mdu.IDMODULO = opc.OPCMODULO
WHERE mdu.MODNOMBRE = 'SIGREC'
   AND opc.OPCENLACE = 'incidencias'
   AND opc.OPCDESCRIPCION IN ('Consultar Incidencias, bajas y reposiciones', 'Incidencias, bajas y reposiciones')
/

-- ! COMMIT;
-- ? ROLLBACK;


/*
*  ░ 6. Baja lógica de "Necesidades y presupuesto" y sus submenús (ajuste posterior al alta)
* ============================================================================================================================================= */

-- 6.1 Prevalidación: grupo y submenús (debe devolver 3 filas, todas con OPCESTADO = 1).
--     Binds: :p_modnombre = 'SIGREC', :p_grupo = 'Necesidades y presupuesto'
--     Jerarquía: START WITH el grupo (nivel 1, enlace '#') y CONNECT BY hijos (OPCPADRE).
SELECT
   opc.IDOPCION,
   opc.OPCDESCRIPCION,
   opc.OPCNIVEL,
   opc.OPCPADRE,
   opc.OPCENLACE,
   opc.OPCESTADO
FROM TSOPCION opc
WHERE opc.OPCMODULO IN (
         SELECT mdu.IDMODULO
         FROM TSMODULO mdu
         WHERE mdu.MODNOMBRE = 'SIGREC'
      )
START WITH opc.OPCDESCRIPCION = 'Necesidades y presupuesto'
   AND opc.OPCNIVEL = 1
   AND opc.OPCENLACE = '#'
CONNECT BY PRIOR opc.IDOPCION = opc.OPCPADRE
/

-- 6.2 Baja lógica de los accesos del grupo y sus submenús (esperado: 3 filas).
--     Se ejecuta antes que 6.3. Usuario de auditoría = c_usu_registra del alta (1).
UPDATE TSACCESO acc
   SET acc.ACCESTADO       = 0,
       acc.ACCUSUELIMINA   = 1,
       acc.ACCFECHAELIMINA = SYSDATE
WHERE acc.ACCOPCION IN (
         SELECT opc.IDOPCION
         FROM TSOPCION opc
         WHERE opc.OPCMODULO IN (
                  SELECT mdu.IDMODULO
                  FROM TSMODULO mdu
                  WHERE mdu.MODNOMBRE = 'SIGREC'
               )
         START WITH opc.OPCDESCRIPCION = 'Necesidades y presupuesto'
            AND opc.OPCNIVEL = 1
            AND opc.OPCENLACE = '#'
         CONNECT BY PRIOR opc.IDOPCION = opc.OPCPADRE
      )
/

-- 6.3 Baja lógica de las opciones del grupo y sus submenús (esperado: 3 filas).
--     Criterio de estado: OPCESTADO = 0 (convención de dcl_gestion_accesos.sql).
UPDATE TSOPCION opc
   SET opc.OPCESTADO       = 0,
       opc.OPCUSUELIMINA   = 1,
       opc.OPCFECHAELIMINA = SYSDATE
WHERE opc.IDOPCION IN (
         SELECT sub.IDOPCION
         FROM TSOPCION sub
         WHERE sub.OPCMODULO IN (
                  SELECT mdu.IDMODULO
                  FROM TSMODULO mdu
                  WHERE mdu.MODNOMBRE = 'SIGREC'
               )
         START WITH sub.OPCDESCRIPCION = 'Necesidades y presupuesto'
            AND sub.OPCNIVEL = 1
            AND sub.OPCENLACE = '#'
         CONNECT BY PRIOR sub.IDOPCION = sub.OPCPADRE
      )
/

-- 6.4 Verificación (debe devolver 3 filas, todas con OPCESTADO = 0 y ACCESTADO = 0;
--     y 0 filas en la consulta de opciones activas).
SELECT
   opc.IDOPCION,
   opc.OPCDESCRIPCION,
   opc.OPCNIVEL,
   opc.OPCESTADO,
   acc.IDACCESO,
   acc.ACCESTADO,
   acc.ACCUSUELIMINA,
   acc.ACCFECHAELIMINA
FROM TSOPCION opc
   INNER JOIN TSACCESO acc ON acc.ACCOPCION = opc.IDOPCION
WHERE opc.IDOPCION IN (
         SELECT sub.IDOPCION
         FROM TSOPCION sub
         WHERE sub.OPCMODULO IN (
                  SELECT mdu.IDMODULO
                  FROM TSMODULO mdu
                  WHERE mdu.MODNOMBRE = 'SIGREC'
               )
         START WITH sub.OPCDESCRIPCION = 'Necesidades y presupuesto'
            AND sub.OPCNIVEL = 1
            AND sub.OPCENLACE = '#'
         CONNECT BY PRIOR sub.IDOPCION = sub.OPCPADRE
      )
ORDER BY opc.OPCNIVEL, opc.IDOPCION
/

-- 6.5 Opciones activas que aún cuelgan del grupo (debe devolver 0 filas).
SELECT
   opc.IDOPCION,
   opc.OPCDESCRIPCION,
   opc.OPCESTADO
FROM TSOPCION opc
WHERE opc.OPCESTADO = 1
   AND opc.IDOPCION IN (
         SELECT sub.IDOPCION
         FROM TSOPCION sub
         WHERE sub.OPCMODULO IN (
                  SELECT mdu.IDMODULO
                  FROM TSMODULO mdu
                  WHERE mdu.MODNOMBRE = 'SIGREC'
               )
         START WITH sub.OPCDESCRIPCION = 'Necesidades y presupuesto'
            AND sub.OPCNIVEL = 1
            AND sub.OPCENLACE = '#'
         CONNECT BY PRIOR sub.IDOPCION = sub.OPCPADRE
      )
/

-- ! COMMIT;
-- ? ROLLBACK;


/*
*  ░ 7. Actualización de SISURL del sistema SIGREC (ajuste posterior al alta)
* ============================================================================================================================================= */

-- 7.1 Prevalidación: el sistema debe existir con la URL anterior (debe devolver 1 fila).
SELECT
   sis.IDSISTEMA,
   sis.SISABREVIATURA,
   sis.SISURL,
   sis.SISESTADO
FROM TSSISTEMA sis
WHERE sis.SISABREVIATURA = 'SIGREC'
   AND sis.SISURL = 'http://10.101.0.36:9000/sigrec/#/inicio'
/

-- 7.2 Actualización de SISURL. Debe afectar 1 fila; si afecta otra cantidad, ejecutar ROLLBACK.
--     Usuario de auditoría = c_usu_sistema del alta (7496).
UPDATE TSSISTEMA sis
   SET sis.SISURL          = 'http://172.19.0.51:8090/sigrec/#/inicio',
       sis.SISUSUACTUALIZA = 7496,
       sis.SISFECACTUALIZA = SYSDATE
WHERE sis.SISABREVIATURA = 'SIGREC'
   AND sis.SISURL = 'http://172.19.0.51:9000/sigrec/#/inicio'
/

-- 7.3 Verificación (debe devolver 1 fila, con la URL nueva y SISFECACTUALIZA informado).
SELECT
   sis.IDSISTEMA,
   sis.SISABREVIATURA,
   sis.SISURL,
   sis.SISUSUACTUALIZA,
   sis.SISFECACTUALIZA
FROM TSSISTEMA sis
WHERE sis.SISABREVIATURA = 'SIGREC'
/

-- ! COMMIT;
-- ? ROLLBACK;


SELECT * FROM SGR_CATALOGO;
SELECT * FROM SGR_CENTRO;
SELECT * FROM SGR_CENTRO;
/

SELECT * FROM TGUNIDADORGANICA uo
WHERE
   uo.UORNOMBRE LIKE '%NIÑOS%'
/

SELECT * FROM TGUNIDADORGANICA uo
WHERE
   uo.UOR_UNIDAD_PADRE = 73
/
