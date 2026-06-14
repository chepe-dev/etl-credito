-- ============================================================================
-- FASE 2 Y 3 CONSOLIDADAS: LIMPIEZA, NORMALIZACIÓN Y DEDUPLICACIÓN DE CLIENTES
-- ============================================================================
DROP VIEW IF EXISTS clientes_limpios;

CREATE VIEW clientes_limpios AS
WITH CTE_Clientes_Normalizados AS (
    -- ------------------------------------------------------------------------
    -- CAPA DE LIMPIEZA Y TIPADO (Tu código base funcional)
    -- ------------------------------------------------------------------------
    SELECT 
        id_cliente,
        doc_id,
        
        -- 1. Normalización de Fechas (Convertir DD/MM/AAAA a AAAA-MM-DD)
        CASE 
            WHEN fecha_nacimiento LIKE '%/%' THEN 
                SUBSTR(fecha_nacimiento, 7, 4) || '-' || SUBSTR(fecha_nacimiento, 4, 2) || '-' || SUBSTR(fecha_nacimiento, 1, 2)
            ELSE fecha_nacimiento 
        END AS fecha_nacimiento_limpia,

        -- 2. Limpieza de Ingreso Mensual
        CAST(
            REPLACE(
                REPLACE(
                    ingreso_mensual_declarado, ',', ''
                ),
                TRIM(LTRIM(ingreso_mensual_declarado, 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz. ')), ''
            ) AS REAL
        ) AS ingreso_mensual_limpio,

        -- 3. Normalización de Segmentos
        CASE 
            WHEN UPPER(segmento) IN ('PREMIUM', 'PREMIUN') THEN 'Premium'
            WHEN UPPER(segmento) IN ('RETAIL', 'RETAL') THEN 'Retail'
            WHEN UPPER(segmento) IN ('PYME', 'PYMES') THEN 'Pyme'
            ELSE COALESCE(segmento, 'No Definido')
        END AS segmento_normalizado,

        -- 4. Flags de Control de Calidad
        CASE 
            WHEN doc_id IS NULL OR doc_id = '' THEN 1 ELSE 0 
        END AS flag_doc_id_nulo

    FROM clientes_raw
),

CTE_Resolucion_IdCliente AS (
    -- ------------------------------------------------------------------------
    -- REGLA 1: Eliminar duplicados del mismo id_cliente
    -- ------------------------------------------------------------------------
    SELECT 
        *,
        ROW_NUMBER() OVER(
            PARTITION BY id_cliente 
            ORDER BY 
                flag_doc_id_nulo ASC, 
                ingreso_mensual_limpio DESC,
                CASE WHEN segmento_normalizado != 'No Definido' THEN 1 ELSE 2 END ASC
        ) AS rn_por_id_cliente
    FROM CTE_Clientes_Normalizados
),

CTE_Resolucion_DocId AS (
    -- ------------------------------------------------------------------------
    -- REGLA 2: Resolver colisiones de múltiples id_cliente para un mismo doc_id
    -- ------------------------------------------------------------------------
    SELECT 
        *,
        ROW_NUMBER() OVER(
            PARTITION BY doc_id 
            ORDER BY 
                id_cliente ASC 
        ) AS rn_por_doc_id
    FROM CTE_Resolucion_IdCliente
    WHERE rn_por_id_cliente = 1 AND flag_doc_id_nulo = 0
)

-- ----------------------------------------------------------------            
-- ENSAMBLE FINAL DE LA VISTA UNIFICADA
-- ----------------------------------------------------------------------------
-- 1. Clientes únicos que pasaron ambas reglas de negocio y poseen doc_id válido
SELECT 
    id_cliente,
    doc_id,
    fecha_nacimiento_limpia,
    ingreso_mensual_limpio,
    segmento_normalizado,
    flag_doc_id_nulo
FROM CTE_Resolucion_DocId
WHERE rn_por_doc_id = 1

UNION ALL

-- 2. Clientes que son únicos por id_cliente pero no tienen doc_id 
-- (Se preservan para no perder transaccionalidad histórica, aislándolos de la Regla 2)
SELECT 
    id_cliente,
    doc_id,
    fecha_nacimiento_limpia,
    ingreso_mensual_limpio,
    segmento_normalizado,
    flag_doc_id_nulo
FROM CTE_Resolucion_IdCliente
WHERE rn_por_id_cliente = 1 AND flag_doc_id_nulo = 1;