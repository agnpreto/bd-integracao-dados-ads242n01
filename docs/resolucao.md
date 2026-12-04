# Integração de Dados — Resolução da Atividade

[Enunciado original](Atividade_Integracao_de_Dados.pdf)

## Preparação do ambiente

Para a demonstração, utilizaremos o PostgreSQL online. O script cria as tabelas e insere os registros da planilha original, sem necessidade de instalação local.

- [PostgreSQL online — DB Fiddle](https://dbfiddle.dev/postgres)
- [Script de criação e inserção dos dados](../sql/01_preparar_banco.sql)

Após executar o script, consultamos a tabela de vendas para visualizar os dados disponíveis.

```sql
SELECT * FROM venda;
```

A contagem permite comparar os registros do banco com os da planilha. `COUNT(*)` conta as linhas e `UNION ALL` reúne as contagens.

```sql
SELECT 'fornecedor' AS tabela, COUNT(*) FROM fornecedor
UNION ALL SELECT 'produtos_filial',     COUNT(*) FROM produtos_filial
UNION ALL SELECT 'pedido_compra',       COUNT(*) FROM pedido_compra
UNION ALL SELECT 'entradas_mercadoria', COUNT(*) FROM entradas_mercadoria
UNION ALL SELECT 'venda',               COUNT(*) FROM venda;
```



| Aba | Registros |
|---|---:|
| fornecedor | 20 |
| produtos_filial | 20 |
| pedido_compra | 29 |
| entradas_mercadoria | 20 |
| venda | 33 |
| **Total** | **122** |


## Parte 1 — Documentação do Processo de Importação

> Descreva detalhadamente como foi realizada a importação da planilha para o banco de dados.

Foi desenvolvido um script Python para automatizar a leitura, tratamento e inserção dos registros. O DDL foi ajustado para corrigir nomes, tipos e chaves. A demonstração utiliza a carga SQL preparada para o navegador.

![Recorte da planilha original](planilha_original.png)

[Documentação da importação](parte1_importacao.md) · [Script Python](../scripts/importar.py)

## Parte 2 — Consultas SQL Básicas

### 1. Consumo por produto e mês

> Monte uma consulta que traga o total de vendas, em quantidade e em valores (R$), de cada produto, no mês de fevereiro de 2025.

O WHERE delimita fevereiro, GROUP BY reúne as vendas por produto e SUM soma as quantidades e os valores. Multiplicamos quantidade pelo preço unitário para obter o valor de cada venda.

```sql
SELECT
    produto_id,
    SUM(qtde_vendida) AS quantidade_total,
    SUM(qtde_vendida * valor_unitario) AS valor_total
FROM venda
WHERE data_emissao >= DATE '2025-02-01'
  AND data_emissao < DATE '2025-03-01'
GROUP BY produto_id
ORDER BY produto_id;
```

### 2. Produtos com requisição pendente

> Crie uma consulta para listar os produtos que foram requisitados, mas não recebidos.

O LEFT JOIN mantém pedidos sem entrada correspondente. COALESCE substitui recebimentos ausentes por zero. A diferença entre solicitado e recebido indica a pendência, inclusive parcial. O cruzamento utiliza ordem de compra, produto, item e filial.

```sql
SELECT
    p.pedido_id,
    p.ordem_compra,
    p.produto_id,
    p.descricao_produto,
    p.qtde_pedida,
    COALESCE(e.total_recebido, 0) AS qtde_recebida,
    p.qtde_pedida - COALESCE(e.total_recebido, 0)
        AS qtde_pendente
FROM pedido_compra p
LEFT JOIN (
    SELECT
        ordem_compra,
        produto_id,
        item,
        filial_id,
        SUM(COALESCE(qtde_recebida, 0)) AS total_recebido
    FROM entradas_mercadoria
    GROUP BY
        ordem_compra,
        produto_id,
        item,
        filial_id
) e
    ON p.ordem_compra = e.ordem_compra
   AND p.produto_id = e.produto_id
   AND p.item = e.item
   AND p.filial_id = e.filial_id
WHERE p.qtde_pedida > COALESCE(e.total_recebido, 0)
ORDER BY p.pedido_id, p.produto_id;
```

[Consultas originais](../sql/02_consultas.sql)

## Parte 3 — Transformações de Dados

### 1. Concatenar os campos produto_id e descricao_produto

O operador `||` une código e descrição. COALESCE fornece uma descrição alternativa quando o campo está vazio.

```sql
SELECT
    produto_id || ' - ' ||
    COALESCE(NULLIF(descricao_produto, ''), 'Sem descricao')
        AS produto
FROM pedido_compra;
```

### 2. Transformar o campo de datas para o formato DD/MM/YYYY

TO_CHAR apresenta as datas no formato brasileiro sem alterar o valor armazenado.

```sql
SELECT
    pedido_id,
    produto_id,
    TO_CHAR(data_pedido, 'DD/MM/YYYY') AS data_solicitacao,
    TO_CHAR(data_entrega, 'DD/MM/YYYY') AS data_entrega
FROM pedido_compra;
```

### 3. Retornar os produtos requisitados mais de 10 vezes no período

COUNT conta as requisições por produto e HAVING mantém somente grupos com mais de dez registros. O código original considera todo o ano de 2025, pois o período não foi explicitado nesta questão. Um resultado vazio é válido.

```sql
WITH produtos_frequentes AS (
    SELECT
        produto_id,
        COUNT(*) AS quantidade_requisicoes
    FROM pedido_compra
    WHERE data_pedido >= DATE '2025-01-01'
      AND data_pedido < DATE '2026-01-01'
    GROUP BY produto_id
    HAVING COUNT(*) > 10
)
SELECT
    pc.produto_id || ' - ' ||
    COALESCE(NULLIF(pc.descricao_produto, ''), 'Sem descricao')
        AS "Produto",
    pf.quantidade_requisicoes AS "Qtde Requisitada",
    TO_CHAR(pc.data_pedido, 'DD/MM/YYYY') AS "Data Solicitacao"
FROM pedido_compra pc
JOIN produtos_frequentes pf
    ON pf.produto_id = pc.produto_id
ORDER BY
    pc.produto_id,
    pc.data_pedido,
    pc.pedido_id;
```

Para conferir a frequência existente na base:

```sql
SELECT produto_id, COUNT(*) AS requisicoes FROM pedido_compra WHERE data_pedido >= DATE '2025-01-01' AND data_pedido < DATE '2026-01-01' GROUP BY produto_id ORDER BY requisicoes DESC;
```

### 4. Criar uma trigger que gere automaticamente um novo idfornecedor numérico

A sequência gera números a partir de 1000. A função cria o fornecedor quando o produto não possui identificador e a trigger executa a função antes da inserção. O número é armazenado como texto para manter compatibilidade com os códigos F1–F20.

```sql
CREATE SEQUENCE IF NOT EXISTS fornecedor_id_seq
START WITH 1000
INCREMENT BY 1;

CREATE OR REPLACE FUNCTION gerar_idfornecedor()
RETURNS TRIGGER AS $$
DECLARE
    novo_id TEXT;
BEGIN
    IF NEW.idfornecedor IS NULL OR TRIM(NEW.idfornecedor) = '' THEN
        novo_id := NEXTVAL('fornecedor_id_seq')::TEXT;

        INSERT INTO fornecedor (
            idfornecedor,
            razao_social
        )
        VALUES (
            novo_id,
            'Fornecedor gerado automaticamente'
        );

        NEW.idfornecedor := novo_id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_gerar_idfornecedor
ON produtos_filial;

CREATE TRIGGER trg_gerar_idfornecedor
BEFORE INSERT ON produtos_filial
FOR EACH ROW
EXECUTE FUNCTION gerar_idfornecedor();
```

**Teste da trigger**

Inserimos um produto fictício sem fornecedor e consultamos o vínculo criado. ROLLBACK desfaz os registros de teste (a sequência pode avançar).

```sql
BEGIN;
INSERT INTO produtos_filial (filial_id, produto_id, descricao) VALUES (1, 'DEMO', 'Produto de teste');
SELECT p.produto_id, p.idfornecedor, f.razao_social
FROM produtos_filial p JOIN fornecedor f ON f.idfornecedor = p.idfornecedor
WHERE p.produto_id = 'DEMO';
ROLLBACK;
```

[Transformações originais](../sql/03_transformacoes.sql)

## Parte 4 — Estratégia de Validação com o Cliente

### 1. Quais seriam os principais pontos que você validaria com o cliente?

Faturamento de fevereiro, quantidade vendida, cadastros de produtos e filiais, datas, unidades de medida e correspondência entre pedidos e recebimentos.

### 2. Quais técnicas utilizaria para garantir a exatidão e a precisão dos dados?

Comparação dos totais com a planilha e os controles do cliente, cruzamento de tabelas, conferência de datas e identificação de duplicidades e campos vazios. As inconsistências devem ser confirmadas antes de qualquer correção.

### 3. Quais consultas você deixaria prontas para usar na reunião de validação?

A consulta abaixo reúne os indicadores de fevereiro para comparação com os controles financeiros do cliente.

```sql
SELECT COUNT(*) AS quantidade_vendas, SUM(qtde_vendida) AS quantidade_total, SUM(qtde_vendida * valor_unitario) AS valor_total FROM venda WHERE data_emissao >= DATE '2025-02-01' AND data_emissao < DATE '2025-03-01';
```

A consulta seguinte identifica vendas de fevereiro sem cadastro correspondente de produto e filial.

```sql
SELECT v.venda_id, v.produto_id, v.filial_id FROM venda v LEFT JOIN produtos_filial pf ON pf.filial_id = v.filial_id AND pf.produto_id = v.produto_id WHERE pf.produto_id IS NULL AND v.data_emissao >= DATE '2025-02-01' AND v.data_emissao < DATE '2025-03-01';
```

As verificações gerais complementam a análise do mês.

**Datas inconsistentes**

Identifica entregas anteriores à solicitação.

```sql
SELECT COUNT(*) AS entrega_antes_pedido
FROM pedido_compra
WHERE data_entrega < data_pedido;
```

**Quantidades fracionadas**

Verifica quantidades incompatíveis com a unidade UN.

```sql
SELECT venda_id, qtde_vendida, unidade_medida
FROM venda
WHERE unidade_medida = 'UN'
  AND qtde_vendida <> FLOOR(qtde_vendida)
ORDER BY venda_id;
```

**Ordens de compra**

Identifica ordens iguais a zero.

```sql
SELECT COUNT(*) AS pedidos_sem_ordem
FROM pedido_compra WHERE ordem_compra = 0;
```

[Documentação completa e demais consultas de validação](parte4_validacao.md) · [SQL original](../sql/04_validacao.sql)
