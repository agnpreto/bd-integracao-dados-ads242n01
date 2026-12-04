-- ============================================================================
-- Parte 2 - Consultas SQL
-- Trabalho de Integracao de Dados (ADS242N01)
-- Dupla: Marley Vinicius Pereira Catarino e Eliandra de Souza Vasconcelos
--
-- Execute depois do DDL e da importacao.
-- As consultas usam apenas SQL padrao; as duas funcionam no PostgreSQL 16 e
-- no MySQL 8 (sem prefixo de schema).
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 2.1 Consumo por produto em fevereiro/2025
--     Total vendido em quantidade e em R$ por produto.
--     O intervalo [2025-02-01, 2025-03-01) inclui fevereiro inteiro e nao
--     depende de funcoes de extracao de mes.
-- ----------------------------------------------------------------------------
WITH vendas_fevereiro AS (
    SELECT produto_id,
           SUM(COALESCE(qtde_vendida, 0))                  AS quantidade,
           SUM(COALESCE(qtde_vendida, 0) * valor_unitario) AS valor
    FROM venda
    WHERE data_emissao >= '2025-02-01'
      AND data_emissao <  '2025-03-01'
    GROUP BY produto_id
)
SELECT v.produto_id,
       COALESCE(MAX(p.descricao), 'Produto sem cadastro') AS descricao,
       v.quantidade,
       CAST(v.valor AS DECIMAL(14, 2)) AS valor_vendido
FROM vendas_fevereiro v
LEFT JOIN (
    SELECT produto_id, MAX(descricao) AS descricao
    FROM produtos_filial
    GROUP BY produto_id
) p ON p.produto_id = v.produto_id
GROUP BY v.produto_id, v.quantidade, v.valor
ORDER BY v.produto_id;

-- Conferencia do total geral de fevereiro.
SELECT SUM(COALESCE(qtde_vendida, 0)) AS quantidade_total,
       CAST(SUM(COALESCE(qtde_vendida, 0) * valor_unitario) AS DECIMAL(14, 2)) AS valor_total
FROM venda
WHERE data_emissao >= '2025-02-01'
  AND data_emissao <  '2025-03-01';

-- ----------------------------------------------------------------------------
-- 2.2 Produtos requisitados e nao recebidos
--
--     Interpretacao: o pedido de compra e a requisicao. O produto continua
--     pendente quando:
--       (a) nao existe nenhuma entrada ligada ao pedido; ou
--       (b) a soma do que entrou e menor que a quantidade pedida.
--
--     A ligacao usa ordem_compra + item + produto_id, conforme a observacao do
--     enunciado. O saldo e calculado pela soma real das entradas, e nao apenas
--     pelo campo denormalizado qtde_entregue.
-- ----------------------------------------------------------------------------
WITH recebido AS (
    SELECT ordem_compra,
           item,
           produto_id,
           SUM(COALESCE(qtde_recebida, 0)) AS quantidade_recebida
    FROM entradas_mercadoria
    GROUP BY ordem_compra, item, produto_id
)
SELECT pc.produto_id,
       COALESCE(MAX(pc.descricao_produto), MAX(p.descricao), 'Produto sem cadastro') AS descricao,
       SUM(COALESCE(pc.qtde_pedida, 0)) AS quantidade_pedida,
       COALESCE(SUM(r.quantidade_recebida), 0) AS quantidade_recebida,
       SUM(GREATEST(COALESCE(pc.qtde_pedida, 0) - COALESCE(r.quantidade_recebida, 0), 0)) AS saldo_pendente,
       SUM(CASE WHEN r.ordem_compra IS NULL THEN 1 ELSE 0 END) AS linhas_sem_entrada
FROM pedido_compra pc
LEFT JOIN recebido r
       ON r.ordem_compra = pc.ordem_compra
      AND r.item         = pc.item
      AND r.produto_id   = pc.produto_id
LEFT JOIN (
    SELECT produto_id, MAX(descricao) AS descricao
    FROM produtos_filial
    GROUP BY produto_id
) p ON p.produto_id = pc.produto_id
GROUP BY pc.produto_id
HAVING SUM(GREATEST(COALESCE(pc.qtde_pedida, 0) - COALESCE(r.quantidade_recebida, 0), 0)) > 0
    OR SUM(CASE WHEN r.ordem_compra IS NULL THEN 1 ELSE 0 END) > 0
ORDER BY saldo_pendente DESC, pc.produto_id;

-- Variante detalhada: uma linha por pedido pendente, para conferencia manual.
WITH recebido AS (
    SELECT ordem_compra,
           item,
           produto_id,
           SUM(COALESCE(qtde_recebida, 0)) AS quantidade_recebida
    FROM entradas_mercadoria
    GROUP BY ordem_compra, item, produto_id
)
SELECT pc.pedido_id,
       pc.ordem_compra,
       pc.produto_id,
       pc.descricao_produto,
       pc.qtde_pedida,
       COALESCE(r.quantidade_recebida, 0) AS quantidade_recebida,
       COALESCE(pc.qtde_pedida, 0) - COALESCE(r.quantidade_recebida, 0) AS saldo_pendente
FROM pedido_compra pc
LEFT JOIN recebido r
       ON r.ordem_compra = pc.ordem_compra
      AND r.item         = pc.item
      AND r.produto_id   = pc.produto_id
WHERE COALESCE(pc.qtde_pedida, 0) > COALESCE(r.quantidade_recebida, 0)
ORDER BY pc.pedido_id, pc.item;
