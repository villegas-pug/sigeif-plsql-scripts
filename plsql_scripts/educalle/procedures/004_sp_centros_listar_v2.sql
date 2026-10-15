-- =============================================================
-- Archivo   : procedures/004_sp_centros_listar_v2.sql
-- Propósito : SP SP_LISTAR_CENTROS_V2 (lista centros SIGES / EDUCALLE).
-- Origen    : ddl_educalle.sql (reorganizado sin modificar código)
-- Cambio    : el cursor incluye CENTROUBIGEO (lo lee CentroRepositoryImpl).
-- =============================================================

-- * 1.3.2 Actualizar `SP`
CREATE OR REPLACE PROCEDURE SP_LISTAR_CENTROS_V2 (
   P_ID_SERVICIO        IN NUMBER,
   P_TIPO_CENTRO        IN VARCHAR2,
   P_ID_SERVICIO_PADRE  IN NUMBER,
   P_CURSOR             OUT SYS_REFCURSOR
)
AS
    V_ID_UNIDAD_PADRE NUMBER;
BEGIN
    V_ID_UNIDAD_PADRE :=
        CASE
            WHEN P_ID_SERVICIO_PADRE = 4 THEN -- * 1. SIGES
                CASE
                    WHEN P_ID_SERVICIO = 4 THEN 73
                    WHEN P_ID_SERVICIO IN (5, 7, 8) THEN 90
                    WHEN P_ID_SERVICIO = 6 THEN 1118
                    WHEN P_ID_SERVICIO = 9 THEN 1146
                    WHEN P_ID_SERVICIO = 10 THEN 1166
                    ELSE NULL
                END

            WHEN P_ID_SERVICIO_PADRE = 5 THEN -- * 2. EDUCALLE
               1146

            ELSE NULL
        END;

    -- CASO 1: SERVICIOS DE INTERVENCIÓN
    IF (
           (
                P_ID_SERVICIO_PADRE = 4
                AND P_ID_SERVICIO IN (7, 8, 9, 10)
           )
           OR P_ID_SERVICIO_PADRE = 5
       )
    THEN
        OPEN P_CURSOR FOR
            SELECT
                E.ID_UNIDADORGANICA_PADRE AS IDUNIDADORGANICA,
                TO_CHAR(E.ESP_NOMBRE) AS UORNOMBRE,
                NULL AS TIPO_CENTRO,
                DEP.UBILOCALIDAD AS DEPARTAMENTO,
                PROV.UBILOCALIDAD AS PROVINCIA,
                DIST.UBILOCALIDAD AS DISTRITO,
                CASE
                    WHEN E.ID_PERSONAL IS NULL THEN
                        TO_CHAR(E.ESP_NOMBRE_RESPONSABLE)
                    ELSE
                        PER.PERNOMBRE || ' ' ||
                        PER.PERAPEPATERNO || ' ' ||
                        PER.PERAPEMATERNO
                END AS DIRECTOR,
                E.ID_PERSONAL AS IDPERSONAL,
                E.ESP_UBIGEO AS CENTROUBIGEO, -- * Nuevo
                E.ID_ESP_INTERV AS IDESPINTERV -- * Nuevo
            FROM SSI_ESP_INTERVENCION E
            LEFT JOIN TGUBIGEO DEP
                   ON DEP.UBIDEPARTAMENTO = SUBSTR(E.ESP_UBIGEO, 1, 2)
                  AND DEP.UBIPROVINCIA = '00'
                  AND DEP.UBIDISTRITO = '00'
            LEFT JOIN TGUBIGEO PROV
                   ON PROV.UBIDEPARTAMENTO = SUBSTR(E.ESP_UBIGEO, 1, 2)
                  AND PROV.UBIPROVINCIA = SUBSTR(E.ESP_UBIGEO, 3, 2)
                  AND PROV.UBIDISTRITO = '00'
            LEFT JOIN TGUBIGEO DIST
                   ON DIST.UBIDEPARTAMENTO = SUBSTR(E.ESP_UBIGEO, 1, 2)
                  AND DIST.UBIPROVINCIA = SUBSTR(E.ESP_UBIGEO, 3, 2)
                  AND DIST.UBIDISTRITO = SUBSTR(E.ESP_UBIGEO, 5, 2)
            LEFT JOIN TRPERSONAL TP
                   ON E.ID_PERSONAL = TP.IDPERSONAL
            LEFT JOIN TGPERSONA PER
                   ON TP.PRHPERSONA = PER.IDPERSONA
            WHERE E.ESP_ELIMINADO = 0
              AND E.ESP_ESTADO = 1
              AND E.ID_SERVICIO = P_ID_SERVICIO
              AND E.ID_UNIDADORGANICA_PADRE = V_ID_UNIDAD_PADRE
            ORDER BY E.ESP_NOMBRE;

    -- CASO 2: SERVICIOS NORMALES
    ELSIF P_ID_SERVICIO_PADRE = 4 THEN -- * SIGES
        OPEN P_CURSOR FOR
            SELECT
                A.IDUNIDADORGANICA,
                A.UORNOMBRE,
                CASE
                    WHEN A.UORNOMBRE LIKE 'CAR%'
                         AND A.UORNOMBRE NOT LIKE '%ESPECIALIZADO%'
                         AND A.UORNOMBRE NOT LIKE '%URGENCIA%'
                         AND A.IDUNIDADORGANICA NOT IN (
                             124, 123, 1047, 538, 534, 571,
                             539, 154, 126, 128, 155, 156
                         )
                    THEN 'BÁSICO'

                    WHEN A.UORNOMBRE LIKE '%ESPECIALIZADO%'
                         OR A.IDUNIDADORGANICA IN (
                             124, 123, 1047, 538, 534, 571,
                             539, 154, 126, 128, 155, 156
                         )
                    THEN 'ESPECIALIZADO'

                    WHEN A.UORNOMBRE LIKE '%URGENCIA%'
                    THEN 'URGENCIA'

                    ELSE NULL
                END AS TIPO_CENTRO,
                DEP.UBILOCALIDAD AS DEPARTAMENTO,
                PROV.UBILOCALIDAD AS PROVINCIA,
                DIST.UBILOCALIDAD AS DISTRITO,
                PER.PERNOMBRE || ' ' ||
                PER.PERAPEPATERNO || ' ' ||
                PER.PERAPEMATERNO AS DIRECTOR,
                TP.IDPERSONAL,
                A.UOR_UBIGEO AS CENTROUBIGEO -- * Nuevo
            FROM TGUNIDADORGANICA A
            LEFT JOIN TGUBIGEO DEP
                   ON DEP.UBIDEPARTAMENTO = SUBSTR(A.UOR_UBIGEO, 1, 2)
                  AND DEP.UBIPROVINCIA = '00'
                  AND DEP.UBIDISTRITO = '00'
            LEFT JOIN TGUBIGEO PROV
                   ON PROV.UBIDEPARTAMENTO = SUBSTR(A.UOR_UBIGEO, 1, 2)
                  AND PROV.UBIPROVINCIA = SUBSTR(A.UOR_UBIGEO, 3, 2)
                  AND PROV.UBIDISTRITO = '00'
            LEFT JOIN TGUBIGEO DIST
                   ON DIST.UBIDEPARTAMENTO = SUBSTR(A.UOR_UBIGEO, 1, 2)
                  AND DIST.UBIPROVINCIA = SUBSTR(A.UOR_UBIGEO, 3, 2)
                  AND DIST.UBIDISTRITO = SUBSTR(A.UOR_UBIGEO, 5, 2)
            LEFT JOIN TRPERSONAL TP
                   ON TP.IDPERSONAL = A.UOR_DIRECTOR
            LEFT JOIN TGPERSONA PER
                   ON PER.IDPERSONA = TP.PRHPERSONA
            WHERE A.UORELIMINADO = 0
              AND A.UORESTADO = 1
              AND A.UOR_TIPO_CENTRO NOT IN (3857)
              AND A.IDUNIDADORGANICA NOT IN (332, 343, 344, 511)
              AND (
                    A.UOR_UNIDAD_PADRE = V_ID_UNIDAD_PADRE
                    OR (
                        A.IDUNIDADORGANICA = V_ID_UNIDAD_PADRE
                        AND A.UOR_UNIDAD_PADRE IS NULL
                    )
                  )
              AND (
                    P_TIPO_CENTRO = '-1'
                    OR P_TIPO_CENTRO IS NULL
                    OR (
                        P_TIPO_CENTRO = '1'
                        AND A.UORNOMBRE LIKE 'CAR%'
                        AND A.UORNOMBRE NOT LIKE '%ESPECIALIZADO%'
                        AND A.UORNOMBRE NOT LIKE '%URGENCIA%'
                        AND A.IDUNIDADORGANICA NOT IN (
                            124, 123, 1047, 538, 534, 571,
                            539, 154, 126, 128, 155, 156
                        )
                    )
                    OR (
                        P_TIPO_CENTRO = '2'
                        AND (
                            A.UORNOMBRE LIKE '%ESPECIALIZADO%'
                            OR A.IDUNIDADORGANICA IN (
                                124, 123, 1047, 538, 534, 571,
                                539, 154, 126, 128, 155, 156
                            )
                        )
                    )
                    OR (
                        P_TIPO_CENTRO = '3'
                        AND A.UORNOMBRE LIKE '%URGENCIA%'
                    )
                  )
            ORDER BY A.UORNOMBRE;

    ELSE
        -- Cursor vacío para evitar devolver un cursor sin abrir
        OPEN P_CURSOR FOR
            SELECT
                CAST(NULL AS NUMBER) AS IDUNIDADORGANICA,
                CAST(NULL AS VARCHAR2(500)) AS UORNOMBRE,
                CAST(NULL AS VARCHAR2(100)) AS TIPO_CENTRO,
                CAST(NULL AS VARCHAR2(200)) AS DEPARTAMENTO,
                CAST(NULL AS VARCHAR2(200)) AS PROVINCIA,
                CAST(NULL AS VARCHAR2(200)) AS DISTRITO,
                CAST(NULL AS VARCHAR2(500)) AS DIRECTOR,
                CAST(NULL AS NUMBER) AS IDPERSONAL,
                CAST(NULL AS NUMBER) AS CENTROUBIGEO -- * Nuevo
            FROM DUAL
            WHERE 1 = 0;
    END IF;
END SP_LISTAR_CENTROS_V2;
/

-- ! COMMIT;
