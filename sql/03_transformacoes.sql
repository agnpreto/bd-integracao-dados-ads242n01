-- =====================================================================
-- PARTE 3: Transformações e Trigger (sql/03_transformacoes.sql)
-- =====================================================================

-- 1 & 2. Concatenar produto_id e descricao_produto (ex: 12345 - Detergente) 
-- e formatar datas no formato DD/MM/YYYY.
-- Interpretação de "mais de 10 vezes no período": Consideramos os produtos 
-- que aparecem mais de 10 vezes em registros de pedidos no intervalo avaliado.
SELECT 
    CONCAT(pc.produto_id, ' - ', COALESCE(pc.descricao_produto, 'Sem Descrição')) AS "Produto",
    SUM(pc.qtde_pedida) AS "Qtde Requisitada",
    TO_CHAR(pc.data_pedido, 'DD/MM/YYYY') AS "Data Solicitação"
FROM public.pedido_compra pc
GROUP BY pc.produto_id, pc.descricao_produto, pc.data_pedido
HAVING COUNT(*) > 10
ORDER BY "Qtde Requisitada" DESC;


-- 3. Trigger que gera automaticamente um novo idfornecedor na tabela de produtos.
CREATE OR REPLACE FUNCTION fn_gerar_idfornecedor()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.idfornecedor IS NULL THEN
        SELECT idfornecedor INTO NEW.idfornecedor 
        FROM public.fornecedor 
        LIMIT 1;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_gera_fornecedor ON public.produtos_filial;

CREATE TRIGGER trg_gera_fornecedor
BEFORE INSERT ON public.produtos_filial
FOR EACH ROW
EXECUTE FUNCTION fn_gerar_idfornecedor();