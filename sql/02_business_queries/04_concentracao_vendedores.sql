-- ============================================================
-- Pergunta de negócio 04
-- Requerente: Comercial
-- Pergunta: 
-- - Poucos vendedores concentram a maior parte da nossa receita?
-- - Se um desses grandes vendedores saísse da plataforma amanhã, qual seria o impacto?

-- Decisões de recorte aplicadas:
-- - Recorte temporal: aplicado via vw_stg_orders_validos
--   (ver validacao/02_recorte_temporal.sql)
-- - Pedidos com order_status = 'canceled' não contam como receita
-- - Só entram vendedores com ao menos uma venda válida no
-- 	 período.
 
-- Receita é a soma do preço dos itens do pedido, sem frete (ver cabeçalho
-- da query 01). É o valor vendido pelo vendedor, não a receita da
-- plataforma, que normalmente seria uma comissão sobre esse valor
-- (o dataset não traz essa taxa).

-- Vendedores são ranqueados da maior para a menor receita
-- (ROW_NUMBER, com seller_id como desempate para ordem determinística).
-- A participação acumulada usa ROWS BETWEEN UNBOUNDED PRECEDING AND
-- CURRENT ROW para que vendedores empatados não recebam o mesmo
-- acumulado.

-- A receita é acumulada nos 20 meses do recorte, então um vendedor com 
-- poucas vendas pode ser um vendedor novo, e não um vendedor pequeno de verdade.
-- ============================================================

WITH receita_vendedor AS (
	SELECT
	    oi.seller_id,
	    SUM(oi.price) AS receita
	FROM order_items oi
	JOIN vw_stg_orders_validos vsov
	    ON oi.order_id = vsov.order_id
	WHERE vsov.order_status != 'canceled'
	GROUP BY oi.seller_id
),
ranking AS (
    SELECT
        seller_id,
        receita,
        ROW_NUMBER() OVER (ORDER BY receita DESC, seller_id) AS posicao, 	-- Ranqueia os vendedores sem repetir posições
        COUNT(*) OVER () AS total_vendedores,								 
        100.0 * receita / SUM(receita) OVER () AS pct_receita,				-- Calcula a fatia de vendas de cada vendedor do total
        100.0 * SUM(receita) OVER (
            ORDER BY receita DESC, seller_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / SUM(receita) OVER () AS pct_acumulado
    FROM receita_vendedor
)
SELECT
    MAX(total_vendedores) AS total_vendedores,
    ROUND(MAX(pct_receita), 1) AS pct_receita_maior_vendedor,
    ROUND(SUM(pct_receita) FILTER (WHERE posicao <= 10), 1) AS pct_receita_top10_vendedores,
    ROUND(SUM(pct_receita) FILTER (WHERE posicao <= CEIL(total_vendedores * 0.1)), 1) AS pct_receita_top10pct_vendedores, -- Receita dos vendedores top 10%
    MIN(posicao) FILTER (WHERE pct_acumulado >= 80) AS vendedores_para_80pct_receita
FROM ranking;

-- ===================== Achados =====================
-- Resultado:
-- total_vendedores                 = 3029
-- pct_receita_maior_vendedor       = 1,7%
-- pct_receita_top10_vendedores     = 13,2%
-- pct_receita_top10pct_vendedores  = 67,4% (303 vendedores)
-- vendedores_para_80pct_receita    = 537 (17,7% do total)
--
-- A receita do marketplace é concentrada em um núcleo de vendedores, não em poucos gigantes: 
-- 10% dos vendedores (303) respondem por 67,4% da receita, e 17,7% (537) por 80%. Ao mesmo tempo,
-- o maior vendedor individual representa só 1,7% da receita, e os 10 maiores juntos 13,2%, de 
-- modo que a perda de qualquer vendedor isolado teria impacto limitado. Os vendedores das posições
-- 11 a 303 somam cerca de 54% da receita, o que mostra que o núcleo que sustenta a plataforma são
-- algumas centenas de vendedores médios-grandes. O risco relevante é a saída em massa desse núcleo, 
-- não a perda de um grande vendedor.
--
-- Os ~82% restantes dos vendedores geram só 20% da receita. O dataset
-- não tem dados de custo, então não dá para avaliar se essa cauda
-- compensa ou se há espaço para desenvolvê-la.

-- ========= Aprendizados com essa consulta =========
-- ROW_NUMBER() para atribuir posições no ranking sem empate para os vendedores, diferente do que faria a função RANK().
-- OVER () para realizar cálculos de receita para cada vendedor sem subquery.
-- ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW é necessário para que a receita acumulada seja calculada conforme a posição do vendedor.
