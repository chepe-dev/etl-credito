-- ============================================================================
-- FASE 4: VISTA ENRIQUECIDA PARA MODELOS DE RIESGO
-- ============================================================================
DROP VIEW IF EXISTS solicitudes_enriquecidas;

CREATE VIEW solicitudes_enriquecidas AS
SELECT 
    -- 1. Datos Transaccionales (Base de la solicitud)
    s.id_solicitud_limpio AS id_solicitud,
    s.id_cliente_limpio AS id_cliente,
    s.fecha_solicitud_limpia AS fecha_solicitud,
    s.monto_solicitado_limpio AS monto_solicitado,
    s.canal_normalizado AS canal,
    s.producto_normalizado AS producto,
    s.plazo_meses_limpio AS plazo_meses,
    
    -- 2. Datos Demográficos (Perfil del Cliente)
    c.doc_id,
    c.fecha_nacimiento_limpia AS fecha_nacimiento,
    c.ingreso_mensual_limpio AS ingreso_mensual,
    c.segmento_normalizado AS segmento,
    
    -- 3. Comportamiento Crediticio (Buró)
    b.score_buro_limpio AS score_buro,
    b.moras_12m_limpias AS moras_12m,
    b.deuda_total_limpia AS deuda_total,
    b.consulta_ult_90d,

    -- 4. Banderas de Trazabilidad para el Modelo (Model Tracking Flags)
    s.flag_monto_solicitud_invalido,
    
    -- Validamos si el JOIN falló en la dimensión cliente
    CASE WHEN c.id_cliente IS NULL THEN 1 ELSE 0 END AS flag_cliente_no_encontrado,
    
    -- Validamos si el JOIN falló en la dimensión buró
    CASE WHEN b.doc_id IS NULL THEN 1 ELSE 0 END AS flag_sin_historial_buro

FROM solicitudes_limpias s

-- JUSTIFICACIÓN DE NEGOCIO: USO DE LEFT JOIN
-- Utilizamos LEFT JOIN para preservar el universo total de las solicitudes de crédito.
LEFT JOIN clientes_limpios c 
    ON s.id_cliente_limpio = c.id_cliente

-- El cruce con buró requiere el doc_id, el cual lo obtenemos de la tabla de clientes.
LEFT JOIN buro_limpio b 
    ON c.doc_id = b.doc_id;