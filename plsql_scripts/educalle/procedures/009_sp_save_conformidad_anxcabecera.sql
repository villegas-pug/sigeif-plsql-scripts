-- =============================================================
-- Archivo   : procedures/009_sp_save_conformidad_anxcabecera.sql
-- Propósito : SP USP_SISEC_SAVE_CONFORMIDAD_ANXCABECERA (actualiza fecha de inscripción).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- =============================================================

-- * 2.3.2 `USP_SISEC_SAVE_CONFORMIDAD_ANXCABECERA`

-- =============================================================
-- Propósito : Actualizar fecha de inscripción en SSI_ANEXOS_CABECERA.
-- Parámetros:
--   p_id_anexo_cabecera IN SSI_ANEXOS_CABECERA.ID_ANEXO_CABECERA%TYPE
--   p_fecha_inscripcion IN SSI_ANEXOS_CABECERA.FECHA_INSCRIPCION%TYPE
-- Autor     : OpenCode
-- Fecha     : 2026-07-06
-- =============================================================
CREATE OR REPLACE PROCEDURE USP_SISEC_SAVE_CONFORMIDAD_ANXCABECERA (
   p_id_anexo_cabecera IN NUMBER,
   p_fecha_inscripcion IN DATE
)
AS
   v_id_anexo_cabecera NUMBER := p_id_anexo_cabecera;
   v_fecha_inscripcion DATE := p_fecha_inscripcion;
BEGIN
   UPDATE SSI_ANEXOS_CABECERA ac
      SET ac.FECHA_INSCRIPCION = v_fecha_inscripcion,
          ac.FECHA_MODIFICA    = SYSDATE
    WHERE ac.ID_ANEXO_CABECERA = v_id_anexo_cabecera;

   IF SQL%ROWCOUNT = 0 THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(
         -20001,
         'No se encontró SSI_ANEXOS_CABECERA con ID_ANEXO_CABECERA = ' || v_id_anexo_cabecera
      );
   END IF;

   COMMIT;

EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('Error en USP_SISEC_SAVE_CONFORMIDAD_ANXCABECERA');
      DBMS_OUTPUT.PUT_LINE('SQLCODE: ' || SQLCODE);
      DBMS_OUTPUT.PUT_LINE('SQLERRM: ' || SQLERRM);
      RAISE;
END USP_SISEC_SAVE_CONFORMIDAD_ANXCABECERA;
/

-- ! COMMIT;
