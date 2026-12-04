WITH clientes AS(
	SELECT
	        c.customer_unique_id,
	        MIN(o.order_purchase_timestamp) AS primeira_compra,
	        MAX(o.order_purchase_timestamp) AS ultima_compra,
	        COUNT(DISTINCT o.order_id) AS frequencia,			-- DISTINCT para contar os pedidos, não a quantidade de itens
	        SUM(oi.price) AS valor
	FROM vw_stg_orders_validos o
	JOIN customers c ON o.customer_id = c.customer_id
	JOIN order_items oi ON o.order_id = oi.order_id
	WHERE o.order_status != 'canceled'
	GROUP BY c.customer_unique_id
) 
SELECT
    COUNT(*) AS total_clientes,
    COUNT(*) FILTER (WHERE frequencia = 1) AS compra_unica,
    ROUND(100.0 * COUNT(*) FILTER (WHERE frequencia = 1) / COUNT(*), 1) AS pct_compra_unica,
    COUNT(*) FILTER (WHERE frequencia >= 2) AS recorrentes,
    ROUND(100.0 * SUM(valor) FILTER (WHERE frequencia >= 2) / SUM(valor), 1) AS pct_receita_recorrentes,
    ROUND(AVG(valor) FILTER (WHERE frequencia = 1), 2) AS valor_medio_compra_unica,
    ROUND(AVG(valor) FILTER (WHERE frequencia >= 2), 2) AS valor_medio_recorrentes
FROM clientes;