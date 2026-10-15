-- =============================================================
-- Archivo   : procedures/012_sp_esp_intervencion_crud.sql
-- Propósito : SP CRUD único para zonas de intervención (SSI_ESP_INTERVENCION).
-- =============================================================

-- =============================================================
-- Tipo      : PROCEDURE
-- Nombre    : PRC_ESP_INTERVENCION_CRUD
-- Propósito : Crear, leer, actualizar y eliminar (lógico) registros de
--             SSI_ESP_INTERVENCION según p_accion.
-- Parámetros:
--   p_accion                 IN     VARCHAR2 — C crear, R leer, U actualizar, D eliminar
--   p_id_esp_interv          IN OUT SSI_ESP_INTERVENCION.ID_ESP_INTERV%TYPE
--                                   C: se ignora la entrada; el SP genera MAX+1 y lo devuelve
--                                   R: filtro opcional (NULL lista todos los no eliminados)
--                                   U/D: clave obligatoria
--   p_esp_nombre             IN     SSI_ESP_INTERVENCION.ESP_NOMBRE%TYPE — C/U obligatorio (máx. 150)
--   p_esp_ubigeo             IN     SSI_ESP_INTERVENCION.ESP_UBIGEO%TYPE — C/U obligatorio (6 caracteres)
--   p_esp_nombre_responsable IN     SSI_ESP_INTERVENCION.ESP_NOMBRE_RESPONSABLE%TYPE — C/U opcional (máx. 200)
--   p_id_servicio_padre      IN     SSI_ESP_INTERVENCION.ID_SERVICIO_PADRE%TYPE — C/U
--   p_sede                   IN     SSI_ESP_INTERVENCION.SEDE%TYPE — C/U opcional (máx. 500);
--                                   R lo devuelve en el cursor
--   p_cursor                 OUT    SYS_REFCURSOR — resultado de R (NULL en C/U/D); incluye
--                                   SEDE, ID_DEPARTAMENTO/DEPARTAMENTO, ID_PROVINCIA/PROVINCIA e
--                                   ID_DISTRITO/DISTRITO (LEFT JOIN SSI_UBIGEO_NOMBRES
--                                   por ESP_UBIGEO = U_ID_UBIGEO; NULL si el ubigeo no existe)
-- Valores fijos al crear: ID_SERVICIO = 1, ID_UNIDADORGANICA_PADRE = 1146,
--                         ESP_ESTADO = 1, ESP_ELIMINADO = 0.
-- Errores   : -20001 registro no encontrado (U/D)
--             -20002 acción inválida
--             -20003 parámetros obligatorios ausentes o inválidos
-- Notas     : ID_ESP_INTERV no tiene secuencia confirmada en el catálogo;
--             se usa NVL(MAX(ID_ESP_INTERV),0)+1 (riesgo de concurrencia).
-- Autor     : Claude (oracle-plsql-builder)
-- Fecha     : 2026-10-07
-- =============================================================
CREATE OR REPLACE PROCEDURE PRC_ESP_INTERVENCION_CRUD (
   p_accion                 IN     VARCHAR2,
   p_id_esp_interv          IN OUT SSI_ESP_INTERVENCION.ID_ESP_INTERV%TYPE,
   p_esp_nombre             IN     SSI_ESP_INTERVENCION.ESP_NOMBRE%TYPE,
   p_esp_ubigeo             IN     SSI_ESP_INTERVENCION.ESP_UBIGEO%TYPE,
   p_esp_nombre_responsable IN     SSI_ESP_INTERVENCION.ESP_NOMBRE_RESPONSABLE%TYPE,
   p_id_servicio_padre      IN     SSI_ESP_INTERVENCION.ID_SERVICIO_PADRE%TYPE,
   p_sede                   IN     SSI_ESP_INTERVENCION.SEDE%TYPE,
   p_cursor                OUT    SYS_REFCURSOR
)
AS
   c_id_servicio        CONSTANT SSI_ESP_INTERVENCION.ID_SERVICIO%TYPE             := 1;
   c_id_uniorg_padre    CONSTANT SSI_ESP_INTERVENCION.ID_UNIDADORGANICA_PADRE%TYPE := 1146;
   c_estado_activo      CONSTANT SSI_ESP_INTERVENCION.ESP_ESTADO%TYPE              := 1;
   c_no_eliminado       CONSTANT SSI_ESP_INTERVENCION.ESP_ELIMINADO%TYPE           := 0;
   c_eliminado          CONSTANT SSI_ESP_INTERVENCION.ESP_ELIMINADO%TYPE           := 1;

   v_accion             VARCHAR2(1)                                     := UPPER(TRIM(p_accion));
   v_id_esp_interv      SSI_ESP_INTERVENCION.ID_ESP_INTERV%TYPE         := p_id_esp_interv;
   v_esp_nombre         SSI_ESP_INTERVENCION.ESP_NOMBRE%TYPE            := TRIM(p_esp_nombre);
   v_esp_ubigeo         SSI_ESP_INTERVENCION.ESP_UBIGEO%TYPE            := TRIM(p_esp_ubigeo);
   v_esp_responsable    SSI_ESP_INTERVENCION.ESP_NOMBRE_RESPONSABLE%TYPE := TRIM(p_esp_nombre_responsable);
   v_id_servicio_padre  SSI_ESP_INTERVENCION.ID_SERVICIO_PADRE%TYPE     := p_id_servicio_padre;
   v_sede               SSI_ESP_INTERVENCION.SEDE%TYPE                  := TRIM(p_sede);
BEGIN
   IF v_accion IS NULL OR v_accion NOT IN ('C', 'R', 'U', 'D') THEN
      RAISE_APPLICATION_ERROR(
         -20002,
         'Acción inválida: ' || NVL(p_accion, 'NULL') || '. Valores permitidos: C, R, U, D'
      );
   END IF;

   -- Validaciones de entrada para C y U
   IF v_accion IN ('C', 'U') THEN
      IF v_esp_nombre IS NULL THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_esp_nombre es obligatorio');
      END IF;
      IF v_esp_ubigeo IS NULL OR LENGTH(v_esp_ubigeo) <> 6 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_esp_ubigeo es obligatorio y debe tener 6 caracteres');
      END IF;
      -- Sede opcional (NULL permitido); máximo 500 caracteres
      IF LENGTH(v_sede) > 500 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_sede excede 500 caracteres');
      END IF;
   END IF;

   -- Clave obligatoria para U y D
   IF v_accion IN ('U', 'D') AND v_id_esp_interv IS NULL THEN
      RAISE_APPLICATION_ERROR(-20003, 'p_id_esp_interv es obligatorio para la acción ' || v_accion);
   END IF;

   IF v_accion = 'C' THEN
      -- Sin secuencia confirmada: se genera MAX+1 (la entrada se ignora)
      SELECT NVL(MAX(esin.ID_ESP_INTERV), 0) + 1
        INTO v_id_esp_interv
        FROM SSI_ESP_INTERVENCION esin;

      INSERT INTO SSI_ESP_INTERVENCION (
         ID_ESP_INTERV,
         ID_SERVICIO,
         ESP_NOMBRE,
         ESP_UBIGEO,
         ESP_NOMBRE_RESPONSABLE,
         ID_UNIDADORGANICA_PADRE,
         ID_SERVICIO_PADRE,
         SEDE,
         ESP_ESTADO,
         ESP_ELIMINADO
      ) VALUES (
         v_id_esp_interv,
         c_id_servicio,
         v_esp_nombre,
         v_esp_ubigeo,
         v_esp_responsable,
         c_id_uniorg_padre,
         v_id_servicio_padre,
         v_sede,
         c_estado_activo,
         c_no_eliminado
      );

      p_id_esp_interv := v_id_esp_interv;
      COMMIT;

   ELSIF v_accion = 'R' THEN
      OPEN p_cursor FOR
         SELECT esin.ID_ESP_INTERV           AS ID_ESP_INTERV,
                esin.ID_SERVICIO             AS ID_SERVICIO,
                esin.ESP_NOMBRE              AS ESP_NOMBRE,
                esin.ESP_UBIGEO              AS ESP_UBIGEO,
                esin.ESP_NOMBRE_RESPONSABLE  AS ESP_NOMBRE_RESPONSABLE,
                esin.ID_UNIDADORGANICA_PADRE AS ID_UNIDADORGANICA_PADRE,
                esin.ID_SERVICIO_PADRE       AS ID_SERVICIO_PADRE,
                esin.ESP_ESTADO              AS ESP_ESTADO,
                esin.SEDE                    AS SEDE,
                ubi.U_ID_DEPARTAMENTO        AS ID_DEPARTAMENTO,
                ubi.U_DEPARTAMENTO           AS DEPARTAMENTO,
                ubi.U_ID_PROVINCIA           AS ID_PROVINCIA,
                ubi.U_PROVINCIA              AS PROVINCIA,
                ubi.U_ID_DISTRITO            AS ID_DISTRITO,
                ubi.U_DISTRITO               AS DISTRITO
           FROM SSI_ESP_INTERVENCION esin
           LEFT JOIN SSI_UBIGEO_NOMBRES ubi ON ubi.U_ID_UBIGEO = esin.ESP_UBIGEO
          WHERE esin.ESP_ELIMINADO = c_no_eliminado
            AND (v_id_esp_interv IS NULL OR esin.ID_ESP_INTERV = v_id_esp_interv)
          ORDER BY esin.ID_ESP_INTERV;

   ELSIF v_accion = 'U' THEN
      UPDATE SSI_ESP_INTERVENCION esin
         SET esin.ESP_NOMBRE             = v_esp_nombre,
             esin.ESP_UBIGEO             = v_esp_ubigeo,
             esin.ESP_NOMBRE_RESPONSABLE = v_esp_responsable,
             esin.ID_SERVICIO_PADRE      = v_id_servicio_padre,
             esin.SEDE                   = v_sede,
             esin.ESP_FEC_ACTUALIZA      = SYSDATE
       WHERE esin.ID_ESP_INTERV = v_id_esp_interv
         AND esin.ESP_ELIMINADO = c_no_eliminado;

      IF SQL%ROWCOUNT = 0 THEN
         ROLLBACK;
         RAISE_APPLICATION_ERROR(
            -20001,
            'No se encontró SSI_ESP_INTERVENCION activa con ID_ESP_INTERV = ' || v_id_esp_interv
         );
      END IF;

      COMMIT;

   ELSIF v_accion = 'D' THEN
      -- Borrado lógico
      UPDATE SSI_ESP_INTERVENCION esin
         SET esin.ESP_ELIMINADO  = c_eliminado,
             esin.ESP_FEC_ELIMINA = SYSDATE
       WHERE esin.ID_ESP_INTERV = v_id_esp_interv
         AND esin.ESP_ELIMINADO = c_no_eliminado;

      IF SQL%ROWCOUNT = 0 THEN
         ROLLBACK;
         RAISE_APPLICATION_ERROR(
            -20001,
            'No se encontró SSI_ESP_INTERVENCION activa con ID_ESP_INTERV = ' || v_id_esp_interv
         );
      END IF;

      COMMIT;
   END IF;

EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('Error en PRC_ESP_INTERVENCION_CRUD');
      DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
      RAISE;
END PRC_ESP_INTERVENCION_CRUD;
/

-- ! COMMIT;
