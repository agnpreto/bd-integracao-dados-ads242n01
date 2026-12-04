-- =====================================================================
-- PARTE 2: Consultas SQL (sql/02_consultas.sql)
-- =====================================================================

-- 1. Total vendido em quantidade e em R$ por produto, em fevereiro de 2025.
SELECT 
    v.produto_id,
    SUM(v.qtde_vendida) AS total_qtde_vendida,
    SUM(v.qtde_vendida * v.valor_unitario) AS total_valor_reais
FROM public.venda v
WHERE v.data_emissao >= '2025-02-01' 
  AND v.data_emissao <= '2025-02-28'
GROUP BY v.produto_id
ORDER BY total_valor_reais DESC;


-- 2. Produtos requisitados e não recebidos.
SELECT DISTINCT 
    pc.produto_id, 
    pc.descricao_produto
FROM public.pedido_compra pc
WHERE pc.qtde_pendente > 0 
   OR pc.qtde_entregue = 0;