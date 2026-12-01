# Parte 1 — Documentação do Processo de Importação

## 1. Objetivo

Organizar os dados da rede de lojas em um banco relacional, corrigindo a estrutura e preparando as informações para as consultas solicitadas.

## 2. Ferramentas utilizadas

| Ferramenta | Uso | Motivo |
|---|---|---|
| Python | Importação | Automatizar a leitura e evitar inserções manuais. |
| pandas e openpyxl | Leitura e tratamento do Excel | Organizar as abas e converter valores. |
| psycopg2 | Conexão ao PostgreSQL | Enviar os registros do Python ao banco. |
| PostgreSQL | Banco de dados | Executar consultas e funções solicitadas. |
| MySQL | Estrutura alternativa | Atender ao requisito de dois bancos. |
| Excel | Inspeção da origem | Conferir os dados recebidos. |
| SQL | Estrutura e consultas | Criar tabelas e analisar os registros. |

## 3. Estrutura da planilha

[Planilha original](../dados/base_teste.xlsx)

![Recorte dos dados originais da aba venda](planilha_original.png)

*Recorte gerado a partir dos valores da planilha original, não uma captura do Excel.*

A planilha possui cinco abas e 122 registros.


| Aba | Registros |
|---|---:|
| fornecedor | 20 |
| produtos_filial | 20 |
| pedido_compra | 29 |
| entradas_mercadoria | 20 |
| venda | 33 |
| **Total** | **122** |


### Colunas observadas


| Aba | Colunas |
|---|---|
| fornecedor | idfornecedor, razao_social |
| produtos_filial | filial_id, idproduto, descricao, estoque, preco_unitario, preco_compra, preco_venda, idfornecedor |
| pedido_compra | pedido_id, data_pedido, item, produto_id, descricao_produto, ordem_compra, qtde_pedida, filial_id, data_entrega, qtde_entregue, preco_compra, fornecedor_id |
| entradas_mercadoria | data_entrada, nro_nfe, item, produto_id, descricao_produto, ordem_compra, qtde_recebida, filial_id, custo_unitario |
| venda | venda_id, data_emissao, horariomov, produto_id, qtde_vendida, valor_unitario, filial_id, item, unidade_medida |


Os identificadores de produto e fornecedor são textuais; datas e horários possuem tipos próprios; quantidades e preços são numéricos.

## 4. Tratamentos e correções aplicados

### 4.1 Schema

O DDL foi reescrito porque havia referências a colunas inexistentes e diferenças entre o enunciado e a planilha.

[DDL original](../sql/01_ddl_enunciado.sql) · [PostgreSQL](../sql/01_ddl_postgres.sql) · [MySQL](../sql/01_ddl_mysql.sql)

| Antes | Depois | Motivo |
|---|---|---|
| `decricao` | `descricao` | Corrigir a escrita. |
| `idfonecedor` / `idforncedor` | `idfornecedor` | Padronizar o identificador. |
| PK fornecedor com `idproduto` | Apenas `idfornecedor` | Remover coluna inexistente. |
| PK produto com `idproduto` | `(filial_id, produto_id)` | Identificar o produto por filial. |
| `ordem_compra` ausente nas entradas | Coluna adicionada | Relacionar pedidos e entradas. |
| IDs e itens `float8` | `INTEGER` | Identificadores não precisam de frações. |
| PK composta de venda | `venda_id` | Simplificação para esta base; depende de unicidade. |

Na demonstração, as chaves estrangeiras válidas são adicionadas após a carga com `NOT VALID`, preservando inconsistências antigas para análise. A referência de entradas a `pedido_id` foi omitida porque essa coluna isolada não é única no DDL original. `NOT VALID` não dispensa a conferência de novas inserções.

### 4.2 Dados

| Antes | Tratamento | Motivo |
|---|---|---|
| Datas da planilha | `DATE` | Permitir filtros por período. |
| Horário textual | `TIME` | Padronizar horários. |
| Decimal com vírgula | Conversão numérica | Permitir cálculos. |
| Fornecedor 1–20 | F1–F20 | Compatibilizar com o cadastro. |
| `idproduto` | `produto_id` | Uniformizar o nome. |
| Colunas sem nome | Remoção | Evitar importar campos vazios. |
| Duplicidades | `drop_duplicates` e `ON CONFLICT DO NOTHING` | Evitar repetição de chaves. |

A consulta permite observar os tipos definidos no banco.

```sql
SELECT column_name, data_type FROM information_schema.columns WHERE table_name = 'venda' ORDER BY ordinal_position;
```

### 4.3 Boas práticas

| Prática | Motivo |
|---|---|
| Credenciais por variáveis de ambiente | Evitar senhas fixas no código. |
| `COMMIT` e `ROLLBACK` | Confirmar a carga ou desfazer alterações em caso de erro. |
| Importar fornecedores antes dos produtos | Respeitar dependências entre tabelas. |

## 5. Processo de importação e conferência

[Script Python](../scripts/importar.py)

O script lê as abas, remove linhas e colunas vazias, normaliza os valores e envia os registros ao PostgreSQL. A demonstração utiliza uma carga SQL equivalente preparada separadamente; não comprova a execução do Python nem a implantação local em MySQL.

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


[Resolução da atividade](resolucao.md) · [Validação](parte4_validacao.md)
