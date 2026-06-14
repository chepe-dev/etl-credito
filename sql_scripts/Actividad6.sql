-- ============================================================================
-- FASE 6: REPORTE GERENCIAL DE KPIs (Nivel Directivo)
-- ============================================================================

-- CTE para calcular el DPD promedio asociado a cada solicitud mediante el mapa de contratos
WITH DPD_por_Solicitud AS (
    SELECT 
        cm.id_solicitud,
        AVG(p.dias_atraso_limpios) AS dpd_promedio_contrato
    FROM contratos_map cm
    -- Hacemos INNER JOIN con los pagos limpios para traer solo contratos válidos
    INNER JOIN pagos_limpios p 
        ON cm.id_contrato = p.id_contrato
    -- Filtramos los registros huérfanos que detectamos en la Fase 1
    WHERE cm.id_solicitud IS NOT NULL AND cm.id_solicitud != ''
    GROUP BY cm.id_solicitud
)

-- Consulta Principal del Reporte
SELECT 
    -- 1. Agrupación por Mes y Producto
    strftime('%Y-%m', s.fecha_solicitud) AS Mes,
    s.producto AS Producto,
    
    -- 2. KPI: % Score Bajo
    -- SUPUESTO DE NEGOCIO DOCUMENTADO: Se asume como "Score Bajo" cualquier puntaje 
    -- menor a 600 puntos, considerado perfil subprime en burós tradicionales.
    ROUND(
        SUM(CASE WHEN s.score_buro < 600 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)
    , 2) AS "% Score bajo",
    
    -- 3. KPI: % Registros con Flags de Calidad
    -- Agrupamos cualquier bandera de error detectada en las fases anteriores
    ROUND(
        SUM(CASE WHEN 
            s.flag_monto_solicitud_invalido = 1 OR 
            s.flag_cliente_no_encontrado = 1 OR 
            s.flag_sin_historial_buro = 1 
            THEN 1 ELSE 0 END) * 100.0 / COUNT(*)
    , 2) AS "% Registros con flags de calidad",
    
    -- 4. KPI: DPD Promedio
    -- Obtenemos el atraso promedio real de las solicitudes originadas en ese mes/producto
    ROUND(AVG(d.dpd_promedio_contrato), 2) AS DPD_promedio

FROM solicitudes_enriquecidas s
-- LEFT JOIN para no perder del reporte aquellas solicitudes que aún no tienen pagos/contratos
LEFT JOIN DPD_por_Solicitud d 
    ON s.id_solicitud = CAST(d.id_solicitud AS INTEGER)
GROUP BY 
    strftime('%Y-%m', s.fecha_solicitud),
    s.producto
ORDER BY 
    Mes DESC, 
    "% Score bajo" DESC;