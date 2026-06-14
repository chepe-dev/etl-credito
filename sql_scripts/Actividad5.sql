-- ============================================================================
-- FASE 5: DATA MART DE MANTENIMIENTO, COBROS Y MOROSIDAD
-- ============================================================================
DROP VIEW IF EXISTS datamart_pagos_mensual;

CREATE VIEW datamart_pagos_mensual AS
WITH Pagos_Agrupados_Mes AS (
    -- ------------------------------------------------------------------------
    -- PASO 1: Agregación a nivel Cliente-Mes
    -- ------------------------------------------------------------------------
    SELECT 
        id_cliente,
        -- Extraemos el formato YYYY-MM para crear la cohorte mensual
        strftime('%Y-%m', fecha_pago) AS mes_corte,
        
        -- Métricas de pago
        SUM(monto_pagado_limpio) AS total_pagado_mes,
        COUNT(id_contrato) AS cantidad_pagos_mes,
        
        -- Métricas de morosidad (DPD: Days Past Due)
        ROUND(AVG(dias_atraso_limpios), 2) AS dpd_prom,
        MAX(dias_atraso_limpios) AS dpd_max,
        
        -- Tasa de 30 días: Flag binaria (1 si el cliente tocó mora >= 30 días en el mes, 0 si no)
        CASE WHEN MAX(dias_atraso_limpios) >= 30 THEN 1 ELSE 0 END AS flag_tasa_30_dias

    FROM pagos_limpios
    GROUP BY 
        id_cliente, 
        strftime('%Y-%m', fecha_pago)
)

-- ----------------------------------------------------------------------------
-- PASO 2: Cálculo de Roll Rate Simple usando Funciones de Ventana (Window Functions)
-- ----------------------------------------------------------------------------
SELECT 
    id_cliente,
    mes_corte,
    total_pagado_mes,
    cantidad_pagos_mes,
    dpd_prom,
    dpd_max,
    flag_tasa_30_dias,
    
    -- Obtenemos el DPD máximo que tuvo el cliente en su mes de pago INMEDIATAMENTE ANTERIOR
    LAG(dpd_max) OVER(PARTITION BY id_cliente ORDER BY mes_corte) AS dpd_max_mes_anterior,
    
    -- Lógica de Roll Rate Simple
    -- Evalúa la transición de riesgo del cliente comparando su mora actual vs la del mes pasado
    CASE 
        WHEN LAG(dpd_max) OVER(PARTITION BY id_cliente ORDER BY mes_corte) IS NULL 
            THEN 'Primer Mes de Pago'
        WHEN dpd_max > LAG(dpd_max) OVER(PARTITION BY id_cliente ORDER BY mes_corte) 
            THEN 'Rodó a Peor (Deterioro)'
        WHEN dpd_max < LAG(dpd_max) OVER(PARTITION BY id_cliente ORDER BY mes_corte) 
            THEN 'Rodó a Mejor (Curación)'
        WHEN dpd_max = 0 AND LAG(dpd_max) OVER(PARTITION BY id_cliente ORDER BY mes_corte) = 0 
            THEN 'Se Mantuvo Al Día'
        ELSE 'Se Mantuvo en Mora'
    END AS roll_rate_status

FROM Pagos_Agrupados_Mes;