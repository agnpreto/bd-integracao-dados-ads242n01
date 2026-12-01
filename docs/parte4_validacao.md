# Parte 4 — Estratégia de Validação com o Cliente

## 1. Objetivo da validação

Confirmar com o cliente se os dados das cinco tabelas (`fornecedor`, `produtos_filial`, `pedido_compra`, `entradas_mercadoria` e `venda`) estão corretos, completos e aderentes às informações utilizadas pela empresa.

O foco da reunião é apresentar as inconsistências identificadas na base recebida, cada uma com a consulta SQL que a evidencia e a quantidade de registros afetada.

## 2. Pontos que serão validados

- Quantidade de registros importados por tabela (planilha × banco).
- Existência de registros sem cadastro correspondente (chaves órfãs).
- Consistência temporal (data de entrega anterior ao pedido).
- Coerência de unidade de medida (quantidade fracionada em `UN`).
- Campos obrigatórios sem preenchimento.
- Registros duplicados.
- Diferenças entre planilha original e banco.

## 3. Técnicas utilizadas

- **Conferência de totais:** `COUNT(*)` por tabela, comparando planilha × banco.
- **Verificação de chaves órfãs:** `LEFT JOIN ... WHERE chave IS NULL`.
- **Conferência de datas:** comparação entre datas relacionadas.
- **Verificação de domínio:** quantidade × unidade de medida.
- **Verificação de duplicidade:** `GROUP BY ... HAVING COUNT(*) > 1`.
- **Verificação de campos vazios:** `IS NULL`.
- **Comparação entre tabelas:** divergência entre `qtde_recebida` e `qtde_entregue`.

## 4. Erros encontrados nos dados

A tabela abaixo lista todos os erros identificados nas cinco tabelas, com a consulta correspondente em `sql/04_validacao.sql` e a quantidade de registros retornada.

| # | Tabela | Erro | Consulta em 04_validacao.sql | Registros |
|---|---|---|---|---:|
| 1 | venda × produtos_filial | Vendas com `(filial_id, produto_id)` sem cadastro em `produtos_filial` — produtos P21–P28 e filiais 2 e 3 | Consultas 2 e 3 | 13 |
| 2 | pedido_compra | `data_entrega` anterior a `data_pedido` | Consulta 4 | 20 |
| 3 | venda | Quantidade fracionada em unidade `UN` (vendas 4, 8, 12, 16, 26) | Consulta 5 | 5 |
| 4 | venda | `horariomov` sempre `08:00:00` (sem variação em 33 registros) | Consulta 6 | 33 |
| 5 | pedido_compra | Pedidos com `ordem_compra = 0` (sem vínculo) — pedidos 19 a 29 | Consulta 7 | 11 |
| 6 | entradas_mercadoria × pedido_compra | `qtde_recebida` divergente de `qtde_entregue` | Consultas 8 e 9 | 20 |
| 7 | pedido_compra | `fornecedor_id` numérico (1–20) na planilha, enquanto `fornecedor.idfornecedor` é texto (F1–F20) — corrigido em `importar.py` | Consulta 10 | 20 |

> Consulta 3 detalha os pares `(filial_id, produto_id)` sem cadastro. Consulta 9 detalha a divergência de quantidades por `ordem_compra`.

## 5. Detalhamento dos principais erros

### 5.1 Vendas sem cadastro de produto/filial (13 registros)

Vendas dos produtos P21 a P28 e das filiais 2 e 3 não possuem correspondência em `produtos_filial`, que só cadastra P1–P20 na filial 1.

Na demonstração, a FK é adicionada após a carga como `NOT VALID`, preservando os registros antigos para análise. Novas inserções continuam sujeitas à restrição.

### 5.2 Entrega anterior ao pedido (20 registros)

Em 20 dos 29 pedidos, a `data_entrega` é anterior à `data_pedido`.

Isso indica provável erro de digitação ou inversão de campos na origem. Os registros foram mantidos como estão para validação com o cliente.

### 5.3 Quantidade fracionada em `UN` (5 registros)

As vendas 4, 8, 12, 16 e 26 possuem quantidade fracionada, mas a unidade de medida é `UN`.

Dependendo da regra comercial, pode ser necessário converter a unidade para `KG`, `L` ou outra unidade adequada. Essa decisão deverá ser confirmada pelo cliente.

### 5.4 Pedidos sem ordem de compra (11 registros)

Onze pedidos (19 a 29) possuem `ordem_compra = 0`, indicando ausência de vínculo formal.

Essa situação pode impactar o relacionamento entre `entradas_mercadoria` e `pedido_compra`, sendo necessário confirmar com o cliente se o valor zero representa ausência de ordem de compra ou se existe outra regra de identificação.

### 5.5 Divergência de quantidade recebida (20 registros)

O campo `qtde_recebida` em `entradas_mercadoria` não coincide com o campo `qtde_entregue` registrado em `pedido_compra`.

O cliente precisa definir qual dos dois campos representa a quantidade oficial para controle e conferência das mercadorias.

## 6. Consultas SQL utilizadas na reunião

[DB Fiddle](https://dbfiddle.dev/postgres) · [Preparação do banco](../sql/01_preparar_banco.sql) · [SQL original de validação](../sql/04_validacao.sql)

Após preparar o banco, as consultas abaixo permitem conferir os resultados. As consultas de fevereiro são separadas das verificações gerais da base.

### 6.1 Total de vendas em fevereiro de 2025

```sql
SELECT COUNT(*) AS quantidade_vendas,
       SUM(qtde_vendida) AS quantidade_total,
       SUM(qtde_vendida * valor_unitario) AS valor_total
FROM venda
WHERE data_emissao >= DATE '2025-02-01'
  AND data_emissao < DATE '2025-03-01';
```

**Resultado esperado com a base recebida:**

- Quantidade de vendas: 14.
- Quantidade total vendida: 173,22.
- Valor total: R$ 14.093,17.

### 6.2 Consumo por produto (fevereiro de 2025)

```sql
SELECT produto_id,
       SUM(qtde_vendida) AS quantidade_total,
       SUM(qtde_vendida * valor_unitario) AS valor_total
FROM venda
WHERE data_emissao >= DATE '2025-02-01'
  AND data_emissao < DATE '2025-03-01'
GROUP BY produto_id
ORDER BY quantidade_total DESC;
```

Essa consulta apresenta a quantidade total vendida e o valor movimentado por produto durante fevereiro de 2025.

### 6.3 Vendas por filial (fevereiro de 2025)

```sql
SELECT filial_id,
       COUNT(*) AS quantidade_vendas,
       SUM(qtde_vendida) AS quantidade_total,
       SUM(qtde_vendida * valor_unitario) AS valor_total
FROM venda
WHERE data_emissao >= DATE '2025-02-01'
  AND data_emissao < DATE '2025-03-01'
GROUP BY filial_id
ORDER BY filial_id;
```

Essa consulta permite comparar o volume de vendas entre as filiais no período analisado.

### 6.4 Verificação de registros duplicados

```sql
SELECT venda_id,
       COUNT(*) AS ocorrencias
FROM venda
GROUP BY venda_id
HAVING COUNT(*) > 1;
```

A consulta identifica possíveis duplicidades na chave primária da tabela `venda`.

**Resultado esperado:** nenhum registro duplicado.

### 6.5 Verificação de campos obrigatórios vazios

```sql
SELECT COUNT(*) AS campos_obrigatorios_vazios
FROM venda
WHERE venda_id IS NULL
   OR data_emissao IS NULL
   OR produto_id IS NULL
   OR qtde_vendida IS NULL
   OR valor_unitario IS NULL
   OR filial_id IS NULL;
```

A consulta verifica a existência de campos obrigatórios sem preenchimento na tabela `venda`.

**Resultado esperado:** zero registros com campos obrigatórios vazios.

### 6.6 Verificações gerais da base

**Totais por tabela**

Compara a carga com a planilha.

```sql
SELECT 'fornecedor' AS tabela, COUNT(*) FROM fornecedor
UNION ALL SELECT 'produtos_filial',     COUNT(*) FROM produtos_filial
UNION ALL SELECT 'pedido_compra',       COUNT(*) FROM pedido_compra
UNION ALL SELECT 'entradas_mercadoria', COUNT(*) FROM entradas_mercadoria
UNION ALL SELECT 'venda',               COUNT(*) FROM venda;
```

**Vendas sem cadastro**

O LEFT JOIN mantém vendas sem correspondência.

```sql
SELECT COUNT(*) AS vendas_sem_cadastro
FROM venda v
LEFT JOIN produtos_filial pf
       ON pf.filial_id = v.filial_id AND pf.produto_id = v.produto_id
WHERE pf.produto_id IS NULL;
```

**Produtos e filiais sem cadastro**

DISTINCT evita repetir os pares de produto e filial.

```sql
SELECT DISTINCT v.filial_id, v.produto_id
FROM venda v
LEFT JOIN produtos_filial pf
       ON pf.filial_id = v.filial_id AND pf.produto_id = v.produto_id
WHERE pf.produto_id IS NULL
ORDER BY v.filial_id, v.produto_id;
```

**Datas inconsistentes**

Compara entrega e solicitação.

```sql
SELECT COUNT(*) AS entrega_antes_pedido
FROM pedido_compra
WHERE data_entrega < data_pedido;
```

**Quantidades fracionadas**

FLOOR permite identificar frações.

```sql
SELECT venda_id, qtde_vendida, unidade_medida
FROM venda
WHERE unidade_medida = 'UN'
  AND qtde_vendida <> FLOOR(qtde_vendida)
ORDER BY venda_id;
```

**Horários repetidos**

Agrupa os horários para verificar a concentração.

```sql
SELECT horariomov, COUNT(*) FROM venda
GROUP BY horariomov ORDER BY 2 DESC;
```

**Ordens de compra ausentes**

Identifica ordens iguais a zero.

```sql
SELECT COUNT(*) AS pedidos_sem_ordem
FROM pedido_compra WHERE ordem_compra = 0;
```

**Divergências de quantidade**

Consulta original: compara pelo pedido_id; o vínculo por ordem_compra deve ser confirmado.

```sql
SELECT COUNT(*) AS divergencias_qtde
FROM entradas_mercadoria em
JOIN pedido_compra pc ON pc.pedido_id = em.ordem_compra
WHERE em.qtde_recebida <> pc.qtde_entregue;
```

**Detalhamento das divergências**

Mostra a diferença entre quantidades.

```sql
SELECT em.ordem_compra, em.qtde_recebida, pc.qtde_entregue,
       em.qtde_recebida - pc.qtde_entregue AS diferenca
FROM entradas_mercadoria em
JOIN pedido_compra pc ON pc.pedido_id = em.ordem_compra
ORDER BY em.ordem_compra;
```

**Referências sem cadastro**

Confere fornecedores e referências de entrada; o vínculo de entrada precisa de confirmação.

```sql
SELECT 'pedido_compra.fornecedor_id' AS fk, COUNT(*) FROM pedido_compra pc
LEFT JOIN fornecedor f ON f.idfornecedor = pc.fornecedor_id
WHERE f.idfornecedor IS NULL
UNION ALL
SELECT 'produtos_filial.idfornecedor', COUNT(*) FROM produtos_filial pf
LEFT JOIN fornecedor f ON f.idfornecedor = pf.idfornecedor
WHERE f.idfornecedor IS NULL
UNION ALL
SELECT 'entradas.ordem_compra', COUNT(*) FROM entradas_mercadoria em
LEFT JOIN pedido_compra pc ON pc.pedido_id = em.ordem_compra
WHERE pc.pedido_id IS NULL;
```


## 7. Resultados do teste com a base recebida

A documentação original registra os indicadores abaixo para os 33 registros de venda; as consultas permitem conferi-los na demonstração.

| Indicador | Resultado |
|---|---:|
| Registros analisados em venda | 33 |
| Vendas em fevereiro de 2025 | 14 |
| Quantidade vendida em fevereiro | 173,22 |
| Valor total em fevereiro | R$ 14.093,17 |
| Campos obrigatórios vazios | 0 |
| Duplicidades na PK de venda | 0 |
| Quantidades ou valores não positivos | 0 |
| Datas fora de 2025 | 0 |
| Quantidades fracionadas em UN | 5 |
| Vendas sem cadastro em produtos_filial | 13 |

Os resultados demonstram que, apesar de não terem sido identificados campos obrigatórios vazios, duplicidades na chave primária ou valores não positivos na tabela `venda`, existem inconsistências relacionadas aos cadastros de produtos e filiais e às unidades de medida.

## 8. Apresentação ao cliente

A apresentação dos resultados durante a reunião seguirá a seguinte ordem:

1. **Apresentação dos totais:** demonstrar a quantidade de registros importados por tabela e comparar os valores da planilha com os dados armazenados no PostgreSQL.
2. **Apresentação da lista de erros:** apresentar a tabela de inconsistências, informando a consulta responsável pela identificação e a quantidade de registros afetada.
3. **Detalhamento dos problemas:** demonstrar exemplos dos registros inconsistentes, explicando os impactos nos relacionamentos e nas informações.
4. **Propostas de correção:** apresentar as inconsistências que dependem de confirmação do cliente e discutir possíveis ajustes nas informações de origem.

As correções que dependem de regras comerciais ou operacionais deverão ser realizadas somente após a confirmação do cliente.

## 9. Conclusão

A validação permitiu identificar inconsistências nos dados importados, incluindo problemas de relacionamento entre tabelas, divergências de quantidades, inconsistências temporais e ausência de vínculos em pedidos de compra.

As inconsistências foram mapeadas com consultas SQL reproduzíveis, documentadas em `sql/04_validacao.sql`, permitindo conferir os resultados e apresentar evidências ao cliente.

A reunião terá como objetivo confirmar a origem dos problemas, esclarecer as regras de negócio e definir quais ajustes deverão ser realizados para garantir maior confiabilidade e consistência das informações armazenadas no PostgreSQL.
