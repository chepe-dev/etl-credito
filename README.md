# Pipeline End-to-End de Ingeniería de Datos & Analítica de Riesgo Crediticio

## 📝 Contexto del Proyecto
En el sector financiero, los datos de solicitudes de crédito, historiales de pago y reportes de buró suelen originarse en múltiples plataformas independientes, lo que genera silos de información con graves problemas de calidad, duplicidad y falta de diccionarios estructurados.

Este proyecto implementa una solución completa de **Ingeniería de Datos y Modelado Analítico** utilizando un flujo de trabajo híbrido: **Python** para la exploración inicial y aislamiento de anomalías, y **SQL (SQLite/PostgreSQL)** para el procesamiento formal, la limpieza inmutable y la creación de un **Data Mart de Morosidad** junto a una **Vista Enriquecida** lista para alimentar modelos predictivos de riesgo crediticio o tableros de Business Intelligence (Power BI).

---

## 📐 Arquitectura y Flujo de los Datos
El pipeline sigue una arquitectura inmutable basada en capas operativas, garantizando la integridad de las fuentes de origen:

1. **Capa Raw (Origen):** Ingesta de archivos planos (`.csv`) sin documentación técnica previa (Solicitudes, Clientes, Buró, Pagos e Historial de Contratos).
2. **Capa de Perfilado (Profiling):** Diagnóstico estadístico y análisis de anomalías mediante Python y scripts SQL de control de calidad.
3. **Capa de Limpieza y Normalización (Silver Vistas):** Estandarización de formatos ISO, aislamiento de outliers, corrección de signos y tipado estricto mediante Vistas SQL, protegiendo los datos crudos.
4. **Capa de Enriquecimiento y Negocio (Gold Data Mart):** Unificación dimensional mediante uniones lógicas avanzadas (`LEFT JOIN` / `UNION ALL`) y cálculo de transiciones de riesgo (*Roll Rates*) usando funciones de ventana.

---

## 🐍 Fase de Análisis Exploratorio de Datos (EDA) con Python
Antes de codificar la solución en el motor de base de datos, se utilizaron entornos interactivos de Jupyter Notebooks y la librería `pandas` para realizar un perfilado estadístico rápido e identificar los patrones de ruido en los archivos `.csv` crudos.

### 1. Perfilado de Dimensiones y Variables Nulas
Mediante la ejecución de comandos como `.info()` y `.describe()`, se mapeó el volumen de datos y la presencia de variables opcionales (*nullable*) en las entidades clave:
* **Clientes:** Se identificaron 3,090 registros iniciales donde `doc_id` e `ingreso_mensual_declarado` presentaban datos faltantes. Se detectaron typos crudos en la segmentación corporativa (ej. `retal` por `retail`, `pymes` por `pyme`).
* **Solicitudes:** Se aislaron 194 registros con valores nulos en la columna `producto` y fallos de consistencia en el formato de `id_solicitud`.
* **Buró de Crédito:** Se detectaron 46 registros con valores nulos en la columna `deuda_total`.

### 2. Aislamiento de Duplicados de Negocio
El análisis en Python reveló que la tabla de clientes contenía 90 registros con el mismo `id_cliente`. Al profundizar en el set de datos, se descubrió que 52 de ellos eran registros idénticos en todos sus campos (duplicados exactos del sistema), mientras que los 38 restantes presentaban colisiones de datos que requerían una lógica de priorización en la deduplicación (desarrollada posteriormente en la capa SQL mediante funciones de ventana).

### 3. Análisis Inconsistente de Cadenas (String Formatting)
Se detectó que las variables financieras (`ingreso_mensual_declarado` y `deuda_total`) fueron cargadas erróneamente como tipos de texto (`str`) debido a la inclusión de símbolos monetarios mixtos (`L.`, `HNL`, `L`) y comas de miles. Se utilizaron expresiones regulares en Python para validar los patrones de ruido y estructurar las funciones de reemplazo masivo que posteriormente se migraron a SQL.

### 4. Detección de Anomalías Matemáticas y Outliers
Mediante la graficación de diagramas de caja (`.plot.box()`), se visualizaron anomalías extremas introducidas intencionalmente en los sistemas de origen:
* **Score de Buró:** El diagrama de caja reveló un grupo de registros con un valor atípico fijo de `5000` (fuera del rango estándar de cualquier buró de crédito), distorsionando la media general.
* **Días de Atraso (DPD):** Se detectaron valores mínimos de `-10` días. Comercialmente, un atraso negativo representa un pago anticipado por parte del cliente, por lo que requería ser normalizado a `0` para no alterar los modelos de riesgo.
* **Plazos:** El boxplot de solicitudes expuso plazos de financiamiento en negativo (ej. `-12` meses), identificados como errores de signo en la captura del Core Bancario.

---

## 📊 Diagnóstico de Calidad de Datos (Hallazgos Consolidados en SQL)
Para confirmar las métricas exactas del estado de la base de datos antes de la transformación, se ejecutó un script de perfilado masivo en SQL (`Actividad1.sql`), consolidando la siguiente matriz de diagnóstico:

| Tabla Origen | Variable Afectada | Anomalía Detectada / Métrica | Impacto en el Negocio |
| :--- | :--- | :--- | :--- |
| `clientes_raw` | `fecha_nacimiento` | 302 registros en formato mixto (`DD/MM/AAAA` vs `AAAA-MM-DD`). | Imposibilidad de calcular la edad exacta para políticas de asignación de crédito. |
| `clientes_raw` | `id_cliente` | Presencia de registros repetidos con colisiones de ID. | Distorsión en el conteo de clientes únicos e inflación artificial de la cartera. |
| `buro_credito` | `score_buro` | 12 Outliers irreales con valores fijos de `5000`. | Sesgo severo en la evaluación automatizada y cálculo erróneo del riesgo de impago. |
| `buro_credito` | `moras_12m` | 13 valores en negativo (< 0). | Error sistémico en la métrica histórica de comportamiento de pago del cliente. |
| `pagos_historicos` | `dias_atraso` | 179 registros con montos en cero/vacíos y días en negativo. | Distorsión en el cálculo de provisiones financieras por días de mora reales. |
| `solicitudes_raw` | `plazo_meses` | 40 plazos comerciales registrados en formato negativo. | Inconsistencia en la amortización proyectada de las cuotas del crédito. |

---

## 💾 Implementación de la Solución: Capa de Vistas en SQL (Silver & Gold)
Una vez mapeadas las anomalías, se trasladaron las reglas de negocio a un entorno SQL inmutable para garantizar la persistencia de la historia mediante Vistas (`CREATE VIEW`), evitando alterar los registros crudos originales.

### 🔬 Destacados de Ingeniería de Datos en los Scripts:

* **Deduplicación Jerárquica Multicapa (`Actividad3.sql`):** En lugar de usar un `DISTINCT` plano, se diseñó una estrategia de priorización jerárquica mediante una Common Table Expression (CTE) combinada con funciones de ventana:
```sql
  ROW_NUMBER() OVER(
      PARTITION BY id_cliente 
      ORDER BY flag_doc_id_nulo ASC, ingreso_mensual_limpio DESC
  )
