-- =============================================================
-- Archivo   : procedures/015_sp_institucion_crud.sql
-- Propósito : SP CRUD único para instituciones (TGINSTITUCION).
-- =============================================================

-- =============================================================
-- Tipo      : PROCEDURE
-- Nombre    : PRC_INSTITUCION_CRUD
-- Propósito : Crear, leer, actualizar y eliminar (lógico) registros de
--             TGINSTITUCION según p_accion. Solo gestiona los campos del
--             formulario Institución; CATIDTIPO (Tipo de Institución) se excluye.
-- Parámetros:
--   p_accion          IN     VARCHAR2 — C crear, R leer, U actualizar, D eliminar
--   p_id_institucion  IN OUT TGINSTITUCION.IDINSTITUCION%TYPE
--                            C: se ignora la entrada; el SP genera MAX+1 y lo devuelve
--                            R: filtro opcional (NULL no filtra por id)
--                            U/D: clave obligatoria
--   p_nombre          IN     TGINSTITUCION.INSNOMBRE%TYPE — C/U obligatorio (máx. 120);
--                            R: filtro opcional por nombre (UPPER LIKE '%valor%')
--   p_representante   IN     TGINSTITUCION.INSREPRESENTANTE%TYPE — C/U opcional (máx. 100)
--   p_direccion       IN     TGINSTITUCION.INSDIRECCION%TYPE — C/U opcional (máx. 500)
--   p_telefono        IN     TGINSTITUCION.INSTELEFONO1%TYPE — C/U opcional (máx. 80)
--   p_correo          IN     TGINSTITUCION.INSCORREO%TYPE — C/U opcional (máx. 80)
--   p_ubigeo          IN     TGINSTITUCION.INSUBIGEO%TYPE — C/U obligatorio (6 caracteres)
--   p_usuario         IN     TGINSTITUCION.INSUSUREGISTRA%TYPE — C/U/D obligatorio
--                            (INSUSUREGISTRA en C; INSUSUACTUALIZA en U/D)
--   p_cursor          OUT    SYS_REFCURSOR — resultado de R (NULL en C/U/D); incluye
--                            ID_DEPARTAMENTO/DEPARTAMENTO, ID_PROVINCIA/PROVINCIA e
--                            ID_DISTRITO/DISTRITO (LEFT JOIN SSI_UBIGEO_NOMBRES
--                            por INSUBIGEO = U_ID_UBIGEO; NULL si el ubigeo no existe)
-- Valores fijos al crear: INSCLASIFICACION = 1, INSCATEGORIA = 1, INSPAIS = 9589,
--                         INSESTADO = 1, INSELIMINADO = 0, INSFECREGISTRA = SYSDATE.
-- Errores   : -20001 registro no encontrado (U/D)
--             -20002 acción inválida
--             -20003 parámetros obligatorios ausentes o inválidos
-- Notas     : IDINSTITUCION no tiene PK ni secuencia confirmada en el catálogo;
--             se usa NVL(MAX(IDINSTITUCION),0)+1 (riesgo de concurrencia).
--             El filtro por nombre en R (LIKE '%..%') no usa índice: posible full scan.
--             El borrado lógico no tiene columnas propias de eliminación; se registra
--             INSUSUACTUALIZA / INSFECACTUALIZA.
-- Autor     : Claude (oracle-plsql-builder)
-- Fecha     : 2026-10-13
-- =============================================================
CREATE OR REPLACE PROCEDURE PRC_INSTITUCION_CRUD (
   p_accion          IN     VARCHAR2,
   p_id_institucion  IN OUT TGINSTITUCION.IDINSTITUCION%TYPE,
   p_nombre          IN     TGINSTITUCION.INSNOMBRE%TYPE,
   p_representante   IN     TGINSTITUCION.INSREPRESENTANTE%TYPE,
   p_direccion       IN     TGINSTITUCION.INSDIRECCION%TYPE,
   p_telefono        IN     TGINSTITUCION.INSTELEFONO1%TYPE,
   p_correo          IN     TGINSTITUCION.INSCORREO%TYPE,
   p_ubigeo          IN     TGINSTITUCION.INSUBIGEO%TYPE,
   p_usuario         IN     TGINSTITUCION.INSUSUREGISTRA%TYPE,
   p_cursor          OUT    SYS_REFCURSOR
)
AS
   c_clasificacion   CONSTANT TGINSTITUCION.INSCLASIFICACION%TYPE := 1;
   c_categoria       CONSTANT TGINSTITUCION.INSCATEGORIA%TYPE     := 1;
   c_pais            CONSTANT TGINSTITUCION.INSPAIS%TYPE          := 9589;
   c_estado_activo   CONSTANT TGINSTITUCION.INSESTADO%TYPE        := 1;
   c_no_eliminado    CONSTANT TGINSTITUCION.INSELIMINADO%TYPE     := 0;
   c_eliminado       CONSTANT TGINSTITUCION.INSELIMINADO%TYPE     := 1;

   v_accion          VARCHAR2(1)                              := UPPER(TRIM(p_accion));
   v_id_institucion  TGINSTITUCION.IDINSTITUCION%TYPE         := p_id_institucion;
   v_nombre          TGINSTITUCION.INSNOMBRE%TYPE             := TRIM(p_nombre);
   v_representante   TGINSTITUCION.INSREPRESENTANTE%TYPE      := TRIM(p_representante);
   v_direccion       TGINSTITUCION.INSDIRECCION%TYPE          := TRIM(p_direccion);
   v_telefono        TGINSTITUCION.INSTELEFONO1%TYPE          := TRIM(p_telefono);
   v_correo          TGINSTITUCION.INSCORREO%TYPE             := TRIM(p_correo);
   v_ubigeo          TGINSTITUCION.INSUBIGEO%TYPE             := TRIM(p_ubigeo);
BEGIN
   IF v_accion IS NULL OR v_accion NOT IN ('C', 'R', 'U', 'D') THEN
      RAISE_APPLICATION_ERROR(
         -20002,
         'Acción inválida: ' || NVL(p_accion, 'NULL') || '. Valores permitidos: C, R, U, D'
      );
   END IF;

   -- Validaciones de entrada para C y U
   IF v_accion IN ('C', 'U') THEN
      IF v_nombre IS NULL THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_nombre es obligatorio');
      END IF;
      IF LENGTH(v_nombre) > 120 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_nombre excede 120 caracteres');
      END IF;
      IF v_ubigeo IS NULL OR LENGTH(v_ubigeo) <> 6 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_ubigeo es obligatorio y debe tener 6 caracteres');
      END IF;
      IF LENGTH(v_representante) > 100 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_representante excede 100 caracteres');
      END IF;
      IF LENGTH(v_direccion) > 500 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_direccion excede 500 caracteres');
      END IF;
      IF LENGTH(v_telefono) > 80 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_telefono excede 80 caracteres');
      END IF;
      IF LENGTH(v_correo) > 80 THEN
         RAISE_APPLICATION_ERROR(-20003, 'p_correo excede 80 caracteres');
      END IF;
   END IF;

   -- Usuario obligatorio para acciones que escriben
   IF v_accion IN ('C', 'U', 'D') AND p_usuario IS NULL THEN
      RAISE_APPLICATION_ERROR(-20003, 'p_usuario es obligatorio para la acción ' || v_accion);
   END IF;

   -- Clave obligatoria para U y D
   IF v_accion IN ('U', 'D') AND v_id_institucion IS NULL THEN
      RAISE_APPLICATION_ERROR(-20003, 'p_id_institucion es obligatorio para la acción ' || v_accion);
   END IF;

   IF v_accion = 'C' THEN
      -- Sin PK ni secuencia confirmada: se genera MAX+1 (la entrada se ignora)
      SELECT NVL(MAX(ins.IDINSTITUCION), 0) + 1
        INTO v_id_institucion
        FROM TGINSTITUCION ins;

      INSERT INTO TGINSTITUCION (
         IDINSTITUCION,
         INSNOMBRE,
         INSREPRESENTANTE,
         INSCLASIFICACION,
         INSCATEGORIA,
         INSPAIS,
         INSUBIGEO,
         INSDIRECCION,
         INSTELEFONO1,
         INSCORREO,
         INSESTADO,
         INSELIMINADO,
         INSUSUREGISTRA,
         INSFECREGISTRA
      ) VALUES (
         v_id_institucion,
         v_nombre,
         v_representante,
         c_clasificacion,
         c_categoria,
         c_pais,
         v_ubigeo,
         v_direccion,
         v_telefono,
         v_correo,
         c_estado_activo,
         c_no_eliminado,
         p_usuario,
         SYSDATE
      );

      p_id_institucion := v_id_institucion;
      -- ! COMMIT;

   ELSIF v_accion = 'R' THEN
      OPEN p_cursor FOR
         SELECT ins.IDINSTITUCION   AS IDINSTITUCION,
                ins.INSNOMBRE       AS INSNOMBRE,
                ins.INSREPRESENTANTE AS INSREPRESENTANTE,
                ins.INSDIRECCION    AS INSDIRECCION,
                ins.INSTELEFONO1    AS INSTELEFONO1,
                ins.INSCORREO       AS INSCORREO,
                ins.INSUBIGEO       AS INSUBIGEO,
                ubi.U_ID_DEPARTAMENTO AS ID_DEPARTAMENTO,
                ubi.U_DEPARTAMENTO  AS DEPARTAMENTO,
                ubi.U_ID_PROVINCIA  AS ID_PROVINCIA,
                ubi.U_PROVINCIA     AS PROVINCIA,
                ubi.U_ID_DISTRITO   AS ID_DISTRITO,
                ubi.U_DISTRITO      AS DISTRITO
           FROM TGINSTITUCION ins
           LEFT JOIN SSI_UBIGEO_NOMBRES ubi ON ubi.U_ID_UBIGEO = ins.INSUBIGEO
          WHERE ins.INSELIMINADO = c_no_eliminado
            AND (v_id_institucion IS NULL OR ins.IDINSTITUCION = v_id_institucion)
            AND (v_nombre IS NULL OR UPPER(ins.INSNOMBRE) LIKE '%' || UPPER(v_nombre) || '%')
          ORDER BY ins.IDINSTITUCION;

   ELSIF v_accion = 'U' THEN
      UPDATE TGINSTITUCION ins
         SET ins.INSNOMBRE        = v_nombre,
             ins.INSREPRESENTANTE = v_representante,
             ins.INSDIRECCION     = v_direccion,
             ins.INSTELEFONO1     = v_telefono,
             ins.INSCORREO        = v_correo,
             ins.INSUBIGEO        = v_ubigeo,
             ins.INSUSUACTUALIZA  = p_usuario,
             ins.INSFECACTUALIZA  = SYSDATE
       WHERE ins.IDINSTITUCION = v_id_institucion
         AND ins.INSELIMINADO  = c_no_eliminado;

      IF SQL%ROWCOUNT = 0 THEN
         ROLLBACK;
         RAISE_APPLICATION_ERROR(
            -20001,
            'No se encontró TGINSTITUCION activa con IDINSTITUCION = ' || v_id_institucion
         );
      END IF;

      -- ! COMMIT;

   ELSIF v_accion = 'D' THEN
      -- Borrado lógico
      UPDATE TGINSTITUCION ins
         SET ins.INSELIMINADO    = c_eliminado,
             ins.INSUSUACTUALIZA = p_usuario,
             ins.INSFECACTUALIZA = SYSDATE
       WHERE ins.IDINSTITUCION = v_id_institucion
         AND ins.INSELIMINADO  = c_no_eliminado;

      IF SQL%ROWCOUNT = 0 THEN
         ROLLBACK;
         RAISE_APPLICATION_ERROR(
            -20001,
            'No se encontró TGINSTITUCION activa con IDINSTITUCION = ' || v_id_institucion
         );
      END IF;

      -- ! COMMIT;
   END IF;

EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('Error en PRC_INSTITUCION_CRUD');
      DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
      RAISE;
END PRC_INSTITUCION_CRUD;
/

-- ! COMMIT;
