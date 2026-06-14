-- ============================================================================
-- FASE 1: Exploración y perfilado de datos
-- ============================================================================
--PERFILADO DE CLIENTES
-- Consulta para contar el número total de registros y los nulos en las columnas doc_id e ingreso_mensual_declarado
SELECT 
    COUNT(*) AS total_registros,
    SUM(CASE WHEN doc_id IS NULL OR doc_id = '' THEN 1 ELSE 0 END) AS nulos_doc_id,
    SUM(CASE WHEN ingreso_mensual_declarado IS NULL OR ingreso_mensual_declarado = '' THEN 1 ELSE 0 END) AS nulos_ingreso
FROM clientes_raw;

-- Consulta para identificar clientes con registros duplicados en la tabla clientes_raw
SELECT id_cliente, COUNT(*) AS repeticiones
FROM clientes_raw
GROUP BY id_cliente
HAVING COUNT(*) > 1
ORDER BY repeticiones DESC;

-- Consulta para contar el número de registros con formatos de fecha de nacimiento diferentes
SELECT 
    SUM(CASE WHEN fecha_nacimiento LIKE '%/%' THEN 1 ELSE 0 END) AS formato_slash_DD_MM_AAAA,
    SUM(CASE WHEN fecha_nacimiento LIKE '%-%' THEN 1 ELSE 0 END) AS formato_dash_AAAA_MM_DD
FROM clientes_raw;

-- Consulta para contar el número de registros por segmento en la tabla clientes_raw e identificar Typos en la columna segmento
SELECT segmento, COUNT(*) AS cantidad
FROM clientes_raw
GROUP BY segmento
ORDER BY cantidad DESC;

--PERFILADO DE BURO DE CRÉDITO
-- Consulta para contar el número total de registros y los nulos en las columnas deuda_total, score_buro y moras_12m en la tabla buro_credito
SELECT 
    COUNT(*) AS total_registros,
    SUM(CASE WHEN deuda_total IS NULL OR deuda_total = '' THEN 1 ELSE 0 END) AS nulos_deuda,
    SUM(CASE WHEN score_buro = 5000 THEN 1 ELSE 0 END) AS outliers_score_5000,
    SUM(CASE WHEN moras_12m < 0 THEN 1 ELSE 0 END) AS moras_negativas
FROM buro_credito;

--PERFILADO DE CONTRATOS Y PAGOS HISTORICOS
-- Consulta para contar el número total de registros y los nulos en las columnas id_solicitud en la tabla contratos_map
SELECT 
    COUNT(*) AS total_mapeos,
    SUM(CASE WHEN id_solicitud IS NULL OR id_solicitud = '' THEN 1 ELSE 0 END) AS solicitudes_nulas
FROM contratos_map;

-- Consulta para contar el número total de registros, los nulos en monto_pagado y los valores negativos en dias_atraso en la tabla pagos_historicos
SELECT 
    COUNT(*) AS total_pagos,
    SUM(CASE WHEN monto_pagado = 0 OR monto_pagado IS NULL THEN 1 ELSE 0 END) AS pagos_cero_o_vacio,
    SUM(CASE WHEN dias_atraso < 0 THEN 1 ELSE 0 END) AS dias_atraso_negativos
FROM pagos_historicos;

--PERFILADO DE SOLICITUDES
-- Consulta para contar el número total de registros, los nulos en id_cliente, monto_solicitado, producto y los valores negativos en plazo_meses en la tabla solicitudes_raw
SELECT 
    COUNT(*) AS total_registros,
    SUM(CASE WHEN id_cliente IS NULL THEN 1 ELSE 0 END) AS nulos_id_cliente,
    SUM(CASE WHEN monto_solicitado IS NULL OR monto_solicitado = '' THEN 1 ELSE 0 END) AS montos_nulos_o_vacios,
    SUM(CASE WHEN producto IS NULL OR producto = '' THEN 1 ELSE 0 END) AS nulos_producto,
    SUM(CASE WHEN plazo_meses < 0 THEN 1 ELSE 0 END) AS plazos_negativos
FROM solicitudes_raw;

-- Consulta para contar el número de registros con formatos de id_solicitud diferentes en la tabla solicitudes_raw
SELECT 
    SUM(CASE WHEN id_solicitud LIKE 'SOL-%' THEN 1 ELSE 0 END) AS formato_con_prefijo_SOL,
    SUM(CASE WHEN id_solicitud NOT LIKE 'SOL-%' THEN 1 ELSE 0 END) AS formato_numerico_puro
FROM solicitudes_raw;

-- Consulta para contar el número de registros con formatos de fecha de solicitud diferentes en la tabla solicitudes_raw
SELECT 
    SUM(CASE WHEN fecha_solicitud LIKE '%/%' THEN 1 ELSE 0 END) AS formato_slash_DD_MM_YYYY,
    SUM(CASE WHEN fecha_solicitud LIKE '%-%' THEN 1 ELSE 0 END) AS formato_dash_YYYY_MM_DD
FROM solicitudes_raw;

-- Consulta para contar el número de registros por canal y producto en la tabla solicitudes_raw e identificar posibles Typos
SELECT canal, COUNT(*) AS cantidad FROM solicitudes_raw GROUP BY canal;
SELECT producto, COUNT(*) AS cantidad FROM solicitudes_raw GROUP BY producto;


