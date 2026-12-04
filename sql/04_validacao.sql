-- =====================================================================
-- PARTE 4: Consultas de Validação (sql/04_validacao.sql)
-- =====================================================================

-- Validação de divergências de preços ou quantidades em fevereiro de 2025
SELECT 
    v.venda_id,
    v.data_emissao,
    v.produto_id,
    v.qtde_vendida,
    v.valor_unitario
FROM public.venda v
WHERE v.data_emissao >= '2025-02-01' 
  AND v.data_emissao <= '2025-02-28'
  AND (v.qtde_vendida <= 0 OR v.valor_unitario <= 0);