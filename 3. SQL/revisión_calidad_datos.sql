-- Comportamiento de compra de los clientes | Carlos Abel Salinas de Jesús
-- PostgreSQL. Ejecutar la consulta completa sobre public.customer ya preparada.
-- Solo lectura. No incluye conexión, credenciales, importación ni cambios de datos.
--
-- Calidad: REVISAR indica filas que incumplen una regla del conjunto preparado.
-- Referencia: DIFERENCIA indica un cambio respecto de la muestra del informe.
-- Un cambio de muestra puede ser legítimo. No se debe forzar el resultado.
-- Una misma fila puede aparecer en más de un control.

WITH catalogo (producto, categoria) AS (
    VALUES
        ('Backpack',   'Accessories'),
        ('Belt',       'Accessories'),
        ('Gloves',     'Accessories'),
        ('Handbag',    'Accessories'),
        ('Hat',        'Accessories'),
        ('Jewelry',    'Accessories'),
        ('Scarf',      'Accessories'),
        ('Sunglasses', 'Accessories'),
        ('Blouse',     'Clothing'),
        ('Dress',      'Clothing'),
        ('Hoodie',     'Clothing'),
        ('Jeans',      'Clothing'),
        ('Pants',      'Clothing'),
        ('Shirt',      'Clothing'),
        ('Shorts',     'Clothing'),
        ('Skirt',      'Clothing'),
        ('Socks',      'Clothing'),
        ('Sweater',    'Clothing'),
        ('T-shirt',    'Clothing'),
        ('Boots',      'Footwear'),
        ('Sandals',    'Footwear'),
        ('Shoes',      'Footwear'),
        ('Sneakers',   'Footwear'),
        ('Coat',       'Outerwear'),
        ('Jacket',     'Outerwear')
),
frecuencias (frecuencia, dias) AS (
    VALUES
        ('Weekly', 7), ('Fortnightly', 14), ('Bi-Weekly', 14),
        ('Monthly', 30), ('Quarterly', 90), ('Every 3 Months', 90),
        ('Annually', 365)
),
base AS (
    SELECT
        c.*,
        p.categoria AS categoria_esperada,
        f.dias AS dias_esperados,
        -- Cortes de pd.qcut para esta muestra, con límites superiores incluidos.
        CASE
            WHEN c.age BETWEEN 18 AND 31 THEN 'Young Adult'
            WHEN c.age BETWEEN 32 AND 44 THEN 'Adult'
            WHEN c.age BETWEEN 45 AND 57 THEN 'Middle-aged'
            WHEN c.age BETWEEN 58 AND 70 THEN 'Senior'
        END AS grupo_esperado
    FROM public.customer AS c
    LEFT JOIN catalogo AS p ON p.producto = c.item_purchased
    LEFT JOIN frecuencias AS f ON f.frecuencia = c.frequency_of_purchases
),
resumen AS (
    SELECT
        COUNT(*) AS filas,
        COUNT(DISTINCT customer_id) AS clientes,
        COUNT(DISTINCT item_purchased) AS productos,
        COUNT(DISTINCT category) AS categorias,
        COUNT(customer_id) - COUNT(DISTINCT customer_id) AS repeticiones_id,
        COUNT(*) FILTER (
            WHERE customer_id IS NULL OR age IS NULL OR gender IS NULL
               OR item_purchased IS NULL OR category IS NULL OR purchase_amount IS NULL
               OR location IS NULL OR size IS NULL OR color IS NULL OR season IS NULL
               OR review_rating IS NULL OR subscription_status IS NULL OR shipping_type IS NULL
               OR discount_applied IS NULL OR previous_purchases IS NULL OR payment_method IS NULL
               OR frequency_of_purchases IS NULL OR age_group IS NULL OR purchase_frequency_days IS NULL
        ) AS incompletas,
        COUNT(*) FILTER (
            WHERE TRIM(gender) = '' OR TRIM(item_purchased) = '' OR TRIM(category) = ''
               OR TRIM(location) = '' OR TRIM(size) = '' OR TRIM(color) = '' OR TRIM(season) = ''
               OR TRIM(subscription_status) = '' OR TRIM(shipping_type) = ''
               OR TRIM(discount_applied) = '' OR TRIM(payment_method) = ''
               OR TRIM(frequency_of_purchases) = '' OR TRIM(age_group) = ''
        ) AS vacias,
        COUNT(*) FILTER (WHERE customer_id <= 0) AS id_invalido,
        COUNT(*) FILTER (WHERE purchase_amount <= 0) AS importe_invalido,
        COUNT(*) FILTER (WHERE review_rating NOT BETWEEN 1 AND 5) AS nota_invalida,
        COUNT(*) FILTER (WHERE previous_purchases < 1) AS historial_invalido,
        COUNT(*) FILTER (
            WHERE subscription_status NOT IN ('Yes', 'No')
               OR discount_applied NOT IN ('Yes', 'No')
        ) AS indicadores_invalidos,
        COUNT(*) FILTER (
            WHERE categoria_esperada IS NULL OR category IS NULL OR category <> categoria_esperada
        ) AS producto_invalido,
        COUNT(*) FILTER (
            WHERE dias_esperados IS NULL OR purchase_frequency_days IS NULL
               OR purchase_frequency_days <> dias_esperados
        ) AS frecuencia_invalida,
        COUNT(*) FILTER (
            WHERE grupo_esperado IS NULL OR age_group IS NULL OR age_group <> grupo_esperado
        ) AS grupo_invalido,
        SUM(CAST(purchase_amount AS NUMERIC)) AS ingresos,
        ROUND(AVG(CAST(purchase_amount AS NUMERIC)), 2) AS ticket,
        ROUND(AVG(CAST(review_rating AS NUMERIC)), 2) AS calificacion,
        COUNT(*) FILTER (WHERE discount_applied = 'Yes') AS con_descuento,
        COUNT(*) FILTER (WHERE subscription_status = 'Yes') AS suscritos,
        COUNT(*) FILTER (WHERE previous_purchases = 1) AS nuevos,
        COUNT(*) FILTER (WHERE previous_purchases BETWEEN 2 AND 10) AS recurrentes,
        COUNT(*) FILTER (WHERE previous_purchases > 10) AS leales,
        -- La consulta 9 analiza otro umbral, independiente del segmento de fidelidad.
        COUNT(*) FILTER (WHERE previous_purchases > 5) AS mas_de_cinco,
        COUNT(*) FILTER (
            WHERE previous_purchases > 5 AND subscription_status = 'Yes'
        ) AS suscritos_mas_de_cinco,
        COUNT(*) FILTER (
            WHERE subscription_status = 'Yes' AND gender = 'Male' AND discount_applied = 'Yes'
        ) AS suscritos_hombres_con_descuento
    FROM base
),
controles (codigo, control, observado, esperado) AS (
    SELECT 'C01', 'Filas con algún valor nulo', incompletas, 0 FROM resumen
    UNION ALL SELECT 'C02', 'Filas con texto vacío o solo espacios', vacias, 0 FROM resumen
    UNION ALL SELECT 'C03', 'Repeticiones de ID después de la primera fila', repeticiones_id, 0 FROM resumen
    UNION ALL SELECT 'C04', 'Identificadores sin valor positivo', id_invalido, 0 FROM resumen
    UNION ALL SELECT 'C05', 'Importes sin valor positivo', importe_invalido, 0 FROM resumen
    UNION ALL SELECT 'C06', 'Calificaciones fuera de 1 a 5', nota_invalida, 0 FROM resumen
    UNION ALL SELECT 'C07', 'Historial fuera de los segmentos de la muestra', historial_invalido, 0 FROM resumen
    UNION ALL SELECT 'C08', 'Descuento o suscripción fuera de Yes y No', indicadores_invalidos, 0 FROM resumen
    UNION ALL SELECT 'C09', 'Producto desconocido o categoría incorrecta', producto_invalido, 0 FROM resumen
    UNION ALL SELECT 'C10', 'Frecuencia sin correspondencia con los días', frecuencia_invalida, 0 FROM resumen
    UNION ALL SELECT 'C11', 'Edad fuera del rango o grupo incorrecto', grupo_invalido, 0 FROM resumen
    UNION ALL SELECT 'R01', 'Compras', filas, 3900 FROM resumen
    UNION ALL SELECT 'R02', 'Clientes únicos', clientes, 3900 FROM resumen
    UNION ALL SELECT 'R03', 'Productos', productos, 25 FROM resumen
    UNION ALL SELECT 'R04', 'Categorías', categorias, 4 FROM resumen
    UNION ALL SELECT 'R05', 'Ingresos en USD', ingresos, 233081 FROM resumen
    UNION ALL SELECT 'R06', 'Ticket promedio en USD', ticket, 59.76 FROM resumen
    UNION ALL SELECT 'R07', 'Calificación promedio sobre 5', calificacion, 3.75 FROM resumen
    UNION ALL SELECT 'R08', 'Compras con descuento', con_descuento, 1677 FROM resumen
    UNION ALL SELECT 'R09', 'Clientes con suscripción', suscritos, 1053 FROM resumen
    UNION ALL SELECT 'R10', 'Nuevos, una compra previa', nuevos, 83 FROM resumen
    UNION ALL SELECT 'R11', 'Recurrentes, de 2 a 10 compras previas', recurrentes, 701 FROM resumen
    UNION ALL SELECT 'R12', 'Leales, 11 compras previas o más', leales, 3116 FROM resumen
    UNION ALL SELECT 'R13', 'Clientes con más de 5 compras previas', mas_de_cinco, 3476 FROM resumen
    UNION ALL SELECT 'R14', 'Suscritos con más de 5 compras previas', suscritos_mas_de_cinco, 958 FROM resumen
    UNION ALL SELECT 'R15', 'Suscritos que son hombres con descuento', suscritos_hombres_con_descuento, 1053 FROM resumen
)
SELECT
    codigo,
    CASE WHEN codigo LIKE 'C%' THEN 'Calidad' ELSE 'Referencia' END AS tipo,
    control,
    observado,
    esperado,
    CASE
        WHEN observado = esperado THEN 'OK'
        WHEN codigo LIKE 'C%' THEN 'REVISAR'
        ELSE 'DIFERENCIA'
    END AS estado
FROM controles
ORDER BY codigo;
