-- ============================================================================
-- Parte 3 - Transformacoes de dados
-- Trabalho de Integracao de Dados (ADS242N01)
-- Dupla: Marley Vinicius Pereira Catarino e Eliandra de Souza Vasconcelos
--
-- Referencia: PostgreSQL 16. No fim do arquivo ha as equivalentes MySQL para
-- formatacao de data e para a trigger.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Concatenar produto_id e descricao no formato "12345 - Detergente"
--    A descricao so entra quando existe e nao e vazia.
-- ----------------------------------------------------------------------------

-- 1.1 Pedidos de compra
SELECT pc.pedido_id,
       pc.item,
       CASE
           WHEN pc.descricao_produto IS NOT NULL
            AND TRIM(pc.descricao_produto) <> ''
           THEN CONCAT(pc.produto_id, ' - ', TRIM(pc.descricao_produto))
           ELSE pc.produto_id
       END AS produto,
       pc.qtde_pedida
FROM pedido_compra pc
ORDER BY pc.pedido_id, pc.item;

-- 1.2 Vendas (a descricao vem do cadastro; P21..P28 nao possuem cadastro)
SELECT v.venda_id,
       v.data_emissao,
       CASE
           WHEN p.descricao IS NOT NULL AND TRIM(p.descricao) <> ''
           THEN CONCAT(v.produto_id, ' - ', TRIM(p.descricao))
           ELSE v.produto_id
       END AS produto,
       v.qtde_vendida,
       v.valor_unitario
FROM venda v
LEFT JOIN (
    SELECT produto_id, MAX(descricao) AS descricao
    FROM produtos_filial
    GROUP BY produto_id
) p ON p.produto_id = v.produto_id
ORDER BY v.data_emissao, v.venda_id;

-- 1.3 Cadastro de produtos
SELECT pf.filial_id,
       CONCAT(pf.produto_id, ' - ', pf.descricao) AS produto,
       pf.estoque,
       pf.preco_venda
FROM produtos_filial pf
ORDER BY pf.filial_id, pf.produto_id;

-- ----------------------------------------------------------------------------
-- 2. Datas no formato DD/MM/YYYY (PostgreSQL)
--    MySQL: DATE_FORMAT(data, '%d/%m/%Y')
-- ----------------------------------------------------------------------------
SELECT v.venda_id,
       TO_CHAR(v.data_emissao, 'DD/MM/YYYY') AS data_emissao,
       v.produto_id,
       v.qtde_vendida
FROM venda v
ORDER BY v.data_emissao, v.venda_id;

SELECT pc.pedido_id,
       TO_CHAR(pc.data_pedido, 'DD/MM/YYYY') AS data_pedido,
       TO_CHAR(pc.data_entrega, 'DD/MM/YYYY') AS data_entrega,
       pc.produto_id,
       pc.qtde_pedida
FROM pedido_compra pc
ORDER BY pc.pedido_id, pc.item;

SELECT em.nro_nfe,
       TO_CHAR(em.data_entrada, 'DD/MM/YYYY') AS data_entrada,
       em.ordem_compra,
       em.produto_id,
       em.qtde_recebida
FROM entradas_mercadoria em
ORDER BY em.data_entrada, em.nro_nfe;

-- ----------------------------------------------------------------------------
-- 3. Produtos requisitados mais de 10 vezes no periodo
--
--    INTERPRETACAO: "mais de 10 vezes" foi lido como a quantidade total
--    requisitada maior que 10 unidades no periodo de 01/01/2025 a 31/03/2025.
--    O exemplo do enunciado traz a coluna "Qtde Requisitada" com 15, indicando
--    soma de quantidade, e nao contagem de linhas de pedido.
--
--    A leitura alternativa (mais de 10 linhas de pedido) esta comentada no fim
--    do bloco e, nesta base, retorna zero linhas.
-- ----------------------------------------------------------------------------
SELECT base.produto_id,
       CASE
           WHEN base.descricao IS NULL OR TRIM(base.descricao) = ''
           THEN base.produto_id
           ELSE CONCAT(base.produto_id, ' - ', TRIM(base.descricao))
       END AS produto,
       base.qtde_requisitada,
       TO_CHAR(base.data_solicitacao, 'DD/MM/YYYY') AS data_solicitacao,
       base.num_requisicoes
FROM (
    SELECT pc.produto_id,
           MAX(pc.descricao_produto) AS descricao,
           SUM(COALESCE(pc.qtde_pedida, 0)) AS qtde_requisitada,
           MIN(pc.data_pedido) AS data_solicitacao,
           COUNT(*) AS num_requisicoes
    FROM pedido_compra pc
    WHERE pc.data_pedido BETWEEN '2025-01-01' AND '2025-03-31'
    GROUP BY pc.produto_id
    HAVING SUM(COALESCE(pc.qtde_pedida, 0)) > 10
) base
ORDER BY base.qtde_requisitada DESC, base.produto_id;

/*
-- Leitura alternativa: mais de 10 linhas de pedido no periodo.
SELECT pc.produto_id,
       COUNT(*) AS num_requisicoes,
       SUM(COALESCE(pc.qtde_pedida, 0)) AS qtde_requisitada
FROM pedido_compra pc
WHERE pc.data_pedido BETWEEN '2025-01-01' AND '2025-03-31'
GROUP BY pc.produto_id
HAVING COUNT(*) > 10
ORDER BY num_requisicoes DESC;
*/

-- ----------------------------------------------------------------------------
-- 4. Trigger que gera automaticamente um idfornecedor numerico em produtos
--
--    Se o produto for inserido/atualizado sem idfornecedor, a funcao cria um
--    fornecedor novo (id gerado pela identidade, a partir de 21), grava o id em
--    NEW.idfornecedor e devolve a linha. A FK existente garante o vinculo.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_produto_define_fornecedor()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_id integer;
BEGIN
    IF NEW.idfornecedor IS NULL THEN
        INSERT INTO public.fornecedor (razao_social)
        VALUES ('Fornecedor gerado automaticamente')
        RETURNING idfornecedor INTO v_id;

        NEW.idfornecedor := v_id;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_produto_define_fornecedor ON public.produtos_filial;

CREATE TRIGGER trg_produto_define_fornecedor
BEFORE INSERT OR UPDATE OF idfornecedor ON public.produtos_filial
FOR EACH ROW
EXECUTE FUNCTION public.fn_produto_define_fornecedor();

-- Teste manual (o ROLLBACK desfaz a insercao):
/*
BEGIN;
INSERT INTO public.produtos_filial (filial_id, produto_id, descricao)
VALUES (99, 'TESTE-TRIGGER', 'Produto de teste da trigger')
RETURNING produto_id, idfornecedor;

SELECT idfornecedor, razao_social
FROM public.fornecedor
WHERE idfornecedor >= 21;
ROLLBACK;
*/

-- ----------------------------------------------------------------------------
-- Equivalentes MySQL (executar no cliente MySQL, nao via este arquivo)
-- ----------------------------------------------------------------------------
/*
-- Datas:
SELECT v.venda_id, DATE_FORMAT(v.data_emissao, '%d/%m/%Y') AS data_emissao
FROM venda v;

-- Trigger:
DELIMITER $$
CREATE TRIGGER trg_produto_define_fornecedor
BEFORE INSERT ON produtos_filial
FOR EACH ROW
BEGIN
    IF NEW.idfornecedor IS NULL THEN
        INSERT INTO fornecedor (razao_social)
        VALUES ('Fornecedor gerado automaticamente');
        SET NEW.idfornecedor = LAST_INSERT_ID();
    END IF;
END$$
DELIMITER ;
*/
