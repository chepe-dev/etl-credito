-- ============================================================================
-- FASE 2: Limpieza y normalización en SQL
-- ============================================================================
--LIMPIEZA Y NORMALIZACION DE CLIENTES
DROP VIEW IF EXISTS clientes_limpios;
CREATE VIEW clientes_limpios AS
SELECT 
    id_cliente,
    doc_id,
    
    -- 1. Normalización de Fechas (Convertir DD/MM/AAAA a AAAA-MM-DD)
    CASE 
        WHEN fecha_nacimiento LIKE '%/%' THEN 
            -- Extrae AAAA, MM, DD y los concatena en formato ISO
            SUBSTR(fecha_nacimiento, 7, 4) || '-' || SUBSTR(fecha_nacimiento, 4, 2) || '-' || SUBSTR(fecha_nacimiento, 1, 2)
        ELSE fecha_nacimiento 
    END AS fecha_nacimiento_limpia,

    -- 2. Limpieza de Ingreso Mensual (Remover texto, espacios y comas para castear a REAL)
    CAST(
        REPLACE(
            REPLACE(
                -- Reemplaza cualquier texto común si lo hubiera, aquí quitamos comas primero
                ingreso_mensual_declarado, ',', ''
            ),
            -- Aquí aislamos el número eliminando caracteres no numéricos (adaptar según el patrón exacto)
            -- Nota: Si el patrón es 'H 1,500', eliminamos 'H '
            TRIM(LTRIM(ingreso_mensual_declarado, 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz. ')), ''
        ) AS REAL
    ) AS ingreso_mensual_limpio,

    -- 3. Normalización de Segmentos (Ejemplo de mapeo de typos comunes)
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

FROM clientes_raw;

--LIMPIEZA Y NORMALIZACION DE BURO DE CREDITO
DROP VIEW IF EXISTS buro_limpio;
CREATE VIEW buro_limpio AS
SELECT 
    doc_id,
    
    -- 1. Tratamiento del Score Outlier (Llevar a NULL o un valor bandera coherente)
    CASE 
        WHEN score_buro = 5000 THEN NULL 
        ELSE score_buro 
    END AS score_buro_limpio,

    -- 2. Tratamiento de Moras Negativas (Llevar a 0, asumiendo error de sistema)
    CASE 
        WHEN moras_12m < 0 THEN 0 
        ELSE moras_12m 
    END AS moras_12m_limpias,

    -- 3. Limpieza de Deuda Total (Quitar texto/comas y manejar Nulos)
    -- Si es nulo, para propósitos de riesgo conservador, podríamos dejarlo en 0 o mantener el NULL mapeado con una flag
    CASE 
    WHEN deuda_total IS NULL OR deuda_total = '' THEN 0.0
    ELSE CAST(
        REPLACE(
                LTRIM(deuda_total, 'AHNL. '), 
                ',', 
                ''
            ) 
        AS REAL)
    END AS deuda_total_limpia,
    
    consulta_ult_90d,

    -- 4. Flags de Control de Calidad
    CASE WHEN score_buro = 5000 THEN 1 ELSE 0 END AS flag_score_outlier,
    CASE WHEN moras_12m < 0 THEN 1 ELSE 0 END AS flag_mora_negativa,
    CASE WHEN deuda_total IS NULL OR TRIM(deuda_total, 'AHNL. ') = '' THEN 1 ELSE 0 END AS flag_deuda_nula
FROM buro_credito;

--LIMPIEZA Y NORMALIZACION DE PAGOS HISTORICOS
DROP VIEW IF EXISTS pagos_limpios;
CREATE VIEW pagos_limpios AS
SELECT 
    id_contrato,
    id_cliente,
    fecha_pago,
    
    -- 1. Manejo de montos vacíos o en cero
    COALESCE(monto_pagado, 0.0) AS monto_pagado_limpio,
    
    -- 2. Normalización de Días de Atraso (DPD)
    -- Los días negativos significan pago anticipado, comercialmente es DPD = 0
    CASE 
        WHEN dias_atraso < 0 THEN 0 
        ELSE dias_atraso 
    END AS dias_atraso_limpios,

    -- 3. Flags de Control de Calidad
    CASE WHEN dias_atraso < 0 THEN 1 ELSE 0 END AS flag_pago_anticipado,
    CASE WHEN monto_pagado = 0 OR monto_pagado IS NULL THEN 1 ELSE 0 END AS flag_monto_pago_cero
FROM pagos_historicos;


--LIMPIEZA Y NORMALIZACION DE SOLICITUDES
DROP VIEW IF EXISTS solicitudes_limpias;
CREATE VIEW solicitudes_limpias AS
SELECT 
    -- 1. Estandarizar id_solicitud a ENTERO (Removiendo 'SOL-')
    CAST(
        REPLACE(id_solicitud, 'SOL-', '') 
    AS INTEGER) AS id_solicitud_limpio,

    -- 2. Corregir tipo de id_cliente (De REAL a INTEGER) y manejar nulos
    -- Nota de riesgo: Si id_cliente es nulo, este crédito es "huérfano". Lo dejamos NULL para control.
    CASE 
        WHEN id_cliente IS NULL THEN NULL
        ELSE CAST(id_cliente AS INTEGER) 
    END AS id_cliente_limpio,

    -- 3. Homogeneizar Fechas a YYYY-MM-DD
    CASE 
        WHEN fecha_solicitud LIKE '%/%' THEN 
            SUBSTR(fecha_solicitud, 7, 4) || '-' || SUBSTR(fecha_solicitud, 4, 2) || '-' || SUBSTR(fecha_solicitud, 1, 2)
        ELSE fecha_solicitud 
    END AS fecha_solicitud_limpia,

    -- 4. Limpieza de monto_solicitado (Remover caracteres, letras, símbolos y pasar a REAL)
    -- Si es nulo o vacío, lo dejamos temporalmente en 0.0 pero saltará la flag de calidad de datos
    CASE 
        WHEN monto_solicitado IS NULL OR monto_solicitado = '' THEN 0.0
        ELSE CAST(
            REPLACE(
                REPLACE(
                    TRIM(LTRIM(monto_solicitado, 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz ')), 
                ',', ''), 
            ' ', '') 
        AS REAL)
    END AS monto_solicitado_limpio,

    -- 5. Reparación de Typos en Canal
    CASE 
        WHEN UPPER(canal) IN ('WEB', 'WEEB') THEN 'Web'
        WHEN UPPER(canal) IN ('SUCURSAL', 'SUCURAL') THEN 'Sucursal'
        WHEN UPPER(canal) IN ('ALIADO', 'ALIADOO') THEN 'Aliado'
        ELSE COALESCE(canal, 'Otros')
    END AS canal_normalizado,

    -- 6. Tratamiento de Productos y Nulos (Los 194 nulos se marcan como 'No Especificado')
    CASE 
        WHEN producto IS NULL OR producto = '' THEN 'No Especificado'
        WHEN LOWER(producto) LIKE '%tarjeta%' THEN 'Tarjeta'
        WHEN LOWER(producto) LIKE '%consumo%' THEN 'Consumo'
        WHEN LOWER(producto) LIKE '%auto%' THEN 'Auto'
        WHEN LOWER(producto) LIKE '%hipo%' THEN 'Hipotecario'
        ELSE producto
    END AS producto_normalizado,

    -- 7. Corrección de Plazo Meses Negativos
    -- En riesgo, un plazo negativo es un error sistémico. Aplicamos ABS() para volverlo positivo bajo el supuesto de error de signo.
    CASE 
        WHEN plazo_meses < 0 THEN ABS(plazo_meses)
        ELSE plazo_meses
    END AS plazo_meses_limpio,

    -- 8. Variables / Flags de Control de Calidad (Para la Fase 6 del reporte gerencial)
    CASE WHEN id_solicitud LIKE 'SOL-%' THEN 1 ELSE 0 END AS flag_id_solicitud_formato_incorrecto,
    CASE WHEN id_cliente IS NULL THEN 1 ELSE 0 END AS flag_id_cliente_nulo,
    CASE WHEN fecha_solicitud LIKE '%/%' THEN 1 ELSE 0 END AS flag_fecha_solicitud_anomala,
    CASE WHEN monto_solicitado IS NULL OR LTRIM(monto_solicitado, 'AHNLEMPIR, ') = '' THEN 1 ELSE 0 END AS flag_monto_solicitud_invalido,
    CASE WHEN producto IS NULL OR producto = '' THEN 1 ELSE 0 END AS flag_producto_nulo,
    CASE WHEN plazo_meses < 0 THEN 1 ELSE 0 END AS flag_plazo_negativo

FROM solicitudes_raw;