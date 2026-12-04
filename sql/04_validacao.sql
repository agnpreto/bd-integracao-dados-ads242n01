-- ============================================================================
-- Parte 4 - Consultas de validacao com o cliente (fevereiro/2025)
-- Trabalho de Integracao de Dados (ADS242N01)
-- Dupla: Marley Vinicius Pereira Catarino e Eliandra de Souza Vasconcelos
--
-- As consultas [V1] a [V15] sao somente leitura: nenhuma corrige os dados,
-- pois as divergencias precisam ser confirmadas com o cliente.
-- Referencia: PostgreSQL 16.
-- ============================================================================

-- [V1] Fechamento de fevereiro: linhas, produtos, quantidade e valor.
SELECT COUNT(*)                                                     AS linhas_venda,
       COUNT(DISTINCT produto_id)                                   AS produtos_distintos,
       SUM(COALESCE(qtde_vendida, 0))                               AS quantidade_vendida,
       CAST(SUM(COALESCE(qtde_vendida, 0) * valor_unitario) AS DECIMAL(14, 2)) AS valor_vendido
FROM venda
WHERE data_emissao >= '2025-02-01'
  AND data_emissao <  '2025-03-01';

-- [V2] Vendas de fevereiro por produto.
WITH vendas_fevereiro AS (
    SELECT produto_id,
           SUM(COALESCE(qtde_vendida, 0)) AS quantidade,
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

-- [V3] E01: vendas de produtos sem cadastro.
SELECT v.produto_id,
       COUNT(*) AS linhas_venda,
       SUM(COALESCE(v.qtde_vendida, 0)) AS quantidade_vendida,
       CAST(SUM(COALESCE(v.qtde_vendida, 0) * v.valor_unitario) AS DECIMAL(14, 2)) AS valor_vendido,
       MIN(v.data_emissao) AS primeira_venda,
       MAX(v.data_emissao) AS ultima_venda
FROM venda v
WHERE NOT EXISTS (
    SELECT 1 FROM produtos_filial p WHERE p.produto_id = v.produto_id
)
GROUP BY v.produto_id
ORDER BY v.produto_id;

-- [V3b] O mesmo erro restrito a fevereiro/2025.
SELECT v.produto_id, v.venda_id, v.data_emissao, v.qtde_vendida, v.valor_unitario
FROM venda v
WHERE v.data_emissao >= '2025-02-01'
  AND v.data_emissao <  '2025-03-01'
  AND NOT EXISTS (
      SELECT 1 FROM produtos_filial p WHERE p.produto_id = v.produto_id
  )
ORDER BY v.data_emissao, v.venda_id;

-- [V4] E02: data de entrega anterior a data do pedido.
SELECT pc.pedido_id,
       pc.produto_id,
       pc.data_pedido,
       pc.data_entrega,
       (pc.data_entrega - pc.data_pedido) AS dias_de_diferenca
FROM pedido_compra pc
WHERE pc.data_entrega < pc.data_pedido
ORDER BY pc.pedido_id, pc.item;

-- [V5] E03: entradas sem pedido de compra com a mesma ordem_compra.
SELECT em.data_entrada,
       em.nro_nfe,
       em.ordem_compra,
       em.item,
       em.produto_id,
       em.qtde_recebida
FROM entradas_mercadoria em
WHERE NOT EXISTS (
    SELECT 1 FROM pedido_compra pc WHERE pc.ordem_compra = em.ordem_compra
)
ORDER BY em.ordem_compra, em.item;

-- [V6] E04: pedidos com ordem_compra = 0.
SELECT pc.pedido_id, pc.item, pc.produto_id, pc.qtde_pedida, pc.qtde_entregue
FROM pedido_compra pc
WHERE pc.ordem_compra = 0
ORDER BY pc.pedido_id, pc.item;

-- [V6b] Chaves repetidas no grupo da ordem 0.
SELECT ordem_compra, item, produto_id, COUNT(*) AS repeticoes
FROM pedido_compra
WHERE ordem_compra = 0
GROUP BY ordem_compra, item, produto_id
HAVING COUNT(*) > 1
ORDER BY produto_id;

-- [V7] E05: qtde_entregue do pedido diferente da soma das entradas.
WITH recebido AS (
    SELECT ordem_compra, item, produto_id,
           SUM(COALESCE(qtde_recebida, 0)) AS quantidade_recebida
    FROM entradas_mercadoria
    GROUP BY ordem_compra, item, produto_id
)
SELECT pc.pedido_id,
       pc.ordem_compra,
       pc.produto_id,
       pc.qtde_pedida,
       pc.qtde_entregue,
       COALESCE(r.quantidade_recebida, 0) AS quantidade_nas_entradas,
       COALESCE(pc.qtde_entregue, 0) - COALESCE(r.quantidade_recebida, 0) AS diferenca
FROM pedido_compra pc
LEFT JOIN recebido r
       ON r.ordem_compra = pc.ordem_compra
      AND r.item         = pc.item
      AND r.produto_id   = pc.produto_id
WHERE pc.ordem_compra <> 0
  AND ABS(COALESCE(pc.qtde_entregue, 0) - COALESCE(r.quantidade_recebida, 0)) > 0.001
ORDER BY pc.pedido_id, pc.item;

-- [V8] E06: quantidade recebida maior que a quantidade pedida.
WITH recebido AS (
    SELECT ordem_compra, item, produto_id,
           SUM(COALESCE(qtde_recebida, 0)) AS quantidade_recebida
    FROM entradas_mercadoria
    GROUP BY ordem_compra, item, produto_id
)
SELECT pc.pedido_id,
       pc.ordem_compra,
       pc.produto_id,
       pc.qtde_pedida,
       r.quantidade_recebida,
       r.quantidade_recebida - COALESCE(pc.qtde_pedida, 0) AS excedente
FROM pedido_compra pc
JOIN recebido r
  ON r.ordem_compra = pc.ordem_compra
 AND r.item         = pc.item
 AND r.produto_id   = pc.produto_id
WHERE pc.ordem_compra <> 0
  AND r.quantidade_recebida > COALESCE(pc.qtde_pedida, 0)
ORDER BY pc.pedido_id, pc.item;

-- [V9] E07: pedidos sem nenhuma entrada vinculada.
SELECT pc.pedido_id,
       pc.ordem_compra,
       pc.produto_id,
       pc.qtde_pedida,
       pc.data_pedido,
       pc.data_entrega
FROM pedido_compra pc
WHERE NOT EXISTS (
    SELECT 1
    FROM entradas_mercadoria em
    WHERE em.ordem_compra = pc.ordem_compra
      AND em.item         = pc.item
      AND em.produto_id   = pc.produto_id
)
ORDER BY pc.pedido_id, pc.item;

-- [V10] E08: entrada registrada antes da data do pedido.
SELECT pc.pedido_id,
       pc.ordem_compra,
       pc.produto_id,
       pc.data_pedido,
       em.nro_nfe,
       em.data_entrada
FROM pedido_compra pc
JOIN entradas_mercadoria em
  ON em.ordem_compra = pc.ordem_compra
 AND em.item         = pc.item
 AND em.produto_id   = pc.produto_id
WHERE em.data_entrada < pc.data_pedido
ORDER BY pc.pedido_id, pc.item;

-- [V11] Checagens de qualidade que devem retornar zero ocorrencias.
SELECT 'venda com quantidade nula/negativa' AS problema, COUNT(*) AS ocorrencias
FROM venda
WHERE qtde_vendida IS NULL OR qtde_vendida <= 0
UNION ALL
SELECT 'venda com valor unitario nulo/negativo', COUNT(*)
FROM venda
WHERE valor_unitario IS NULL OR valor_unitario <= 0
UNION ALL
SELECT 'venda sem data de emissao', COUNT(*)
FROM venda
WHERE data_emissao IS NULL
UNION ALL
SELECT 'pedido sem fornecedor valido', COUNT(*)
FROM pedido_compra pc
WHERE pc.fornecedor_id IS NULL
   OR NOT EXISTS (SELECT 1 FROM fornecedor f WHERE f.idfornecedor = pc.fornecedor_id)
UNION ALL
SELECT 'produto com fornecedor inexistente', COUNT(*)
FROM produtos_filial p
WHERE p.idfornecedor IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM fornecedor f WHERE f.idfornecedor = p.idfornecedor)
UNION ALL
SELECT 'entrada de produto sem cadastro', COUNT(*)
FROM entradas_mercadoria em
WHERE NOT EXISTS (SELECT 1 FROM produtos_filial p WHERE p.produto_id = em.produto_id)
UNION ALL
SELECT 'entrada sem data de entrada', COUNT(*)
FROM entradas_mercadoria
WHERE data_entrada IS NULL;

-- [V12] Reconciliacao das contagens da carga.
SELECT 'fornecedor' AS tabela, COUNT(*) AS linhas FROM fornecedor
UNION ALL SELECT 'produtos_filial', COUNT(*) FROM produtos_filial
UNION ALL SELECT 'pedido_compra', COUNT(*) FROM pedido_compra
UNION ALL SELECT 'entradas_mercadoria', COUNT(*) FROM entradas_mercadoria
UNION ALL SELECT 'venda', COUNT(*) FROM venda;

-- [V13] Distribuicao das vendas por mes.
SELECT TO_CHAR(data_emissao, 'YYYY-MM') AS mes,
       COUNT(*) AS linhas,
       SUM(COALESCE(qtde_vendida, 0)) AS quantidade_vendida,
       CAST(SUM(COALESCE(qtde_vendida, 0) * valor_unitario) AS DECIMAL(14, 2)) AS valor_vendido
FROM venda
GROUP BY TO_CHAR(data_emissao, 'YYYY-MM')
ORDER BY mes;

-- [V14] Pendencias de fevereiro por pedido.
WITH recebido AS (
    SELECT ordem_compra, item, produto_id,
           SUM(COALESCE(qtde_recebida, 0)) AS quantidade_recebida
    FROM entradas_mercadoria
    GROUP BY ordem_compra, item, produto_id
)
SELECT pc.pedido_id,
       pc.data_pedido,
       pc.ordem_compra,
       pc.produto_id,
       pc.qtde_pedida,
       COALESCE(r.quantidade_recebida, 0) AS quantidade_recebida,
       GREATEST(COALESCE(pc.qtde_pedida, 0) - COALESCE(r.quantidade_recebida, 0), 0) AS saldo_pendente
FROM pedido_compra pc
LEFT JOIN recebido r
       ON r.ordem_compra = pc.ordem_compra
      AND r.item         = pc.item
      AND r.produto_id   = pc.produto_id
WHERE pc.data_pedido >= '2025-02-01'
  AND pc.data_pedido <  '2025-03-01'
  AND GREATEST(COALESCE(pc.qtde_pedida, 0) - COALESCE(r.quantidade_recebida, 0), 0) > 0
ORDER BY pc.pedido_id, pc.item;

-- [V15] E09: vendas em filiais sem cadastro do produto na propria filial.
SELECT v.filial_id,
       v.produto_id,
       COUNT(*) AS linhas_venda,
       SUM(COALESCE(v.qtde_vendida, 0)) AS quantidade_vendida
FROM venda v
WHERE v.filial_id <> 1
  AND NOT EXISTS (
      SELECT 1
      FROM produtos_filial p
      WHERE p.filial_id = v.filial_id
        AND p.produto_id = v.produto_id
  )
GROUP BY v.filial_id, v.produto_id
ORDER BY v.filial_id, v.produto_id;

-- [V15b] Cobertura do cadastro por filial.
SELECT filial_id, COUNT(*) AS produtos_cadastrados
FROM produtos_filial
GROUP BY filial_id
ORDER BY filial_id;
