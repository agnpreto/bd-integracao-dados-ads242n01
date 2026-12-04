# Parte 1: Documentação do processo de importação

## Ferramenta utilizada
- Python 3 (bibliotecas `pandas` e `psycopg2`) e PostgreSQL.

## Estrutura da planilha

| Aba | Coluna | Tipo | Observação |
| --- | --- | --- | --- |
| `fornecedor` | `idfornecedor`, `razao_social` | Texto | Cadastro mestre de fornecedores. |
| `produtos_filial` | `filial_id`, `produto_id`, `descricao`, `estoque`, `preco_unitario`, `preco_compra`, `preco_venda`, `idfornecedor` | Inteiro / Texto / Decimal | Na planilha a coluna de código vem como `produto_id` (ou `idproduto`). |
| `pedido_compra` | `pedido_id`, `data_pedido`, `item`, `produto_id`, `descricao_produto`, `ordem_compra`, `qtde_pedida`, `filial_id`, `data_entrega`, `qtde_entregue`, `preco_compra`, `fornecedor_id` | Numérico / Data / Texto | Datas vêm em formato serial numérico do Excel. |
| `entradas_mercadoria` | `ordem_compra`, `data_entrada`, `nro_nfe`, `item`, `produto_id`, `descricao_produto`, `qtde_recebida`, `filial_id`, `custo_unitario` | Numérico / Data / Texto | Liga-se ao pedido de compra pelo campo `ordem_compra`. |
| `venda` | `venda_id`, `data_emissao`, `horariomov`, `produto_id`, `qtde_vendida`, `valor_unitario`, `filial_id`, `item`, `unidade_medida` | Numérico / Data / Texto | Registro detalhado de itens vendidos por cupom/nota. |

## Erros encontrados no DDL e como foram corrigidos

| Tabela | Erro | Correção |
| --- | --- | --- |
| `entradas_mercadoria` | A coluna `ordem_compra` era usada na `PRIMARY KEY`, mas não estava declarada na tabela. | Adicionada a coluna `ordem_compra DOUBLE PRECISION DEFAULT 0 NOT NULL` na estrutura da tabela. |
| `produtos_filial` | Erros de digitação (`decricao`, `idfonecedor`), falta de vírgula antes da `CONSTRAINT` e referência à coluna inexistente `idproduto` na PK. | Renomeadas as colunas para `descricao` e `idfornecedor`, adicionada a vírgula e corrigida a PK para `(filial_id, produto_id)`. |
| `fornecedor` | A `PRIMARY KEY` incluía a coluna `idproduto`, que não pertence à tabela. | Alterada a chave primária para `PRIMARY KEY (idforncedor)`. |
| Todas as tabelas | Uso de casts específicos do PostgreSQL (`::character varying`) e sintaxe incompatível com MySQL. | Criadas versões limpas e padronizadas separadamente em `01_ddl_postgres.sql` e `01_ddl_mysql.sql`. |

## Erros encontrados no script de importação e como foram corrigidos

| Erro | Efeito | Correção |
| --- | --- | --- |
| Mapeamento incorreto da coluna `idproduto` em `produtos_filial`. | Falha de `KeyError` ao tentar ler a aba de produtos da planilha. | Adicionada verificação dinâmica para ler `produto_id` caso `idproduto` não exista na aba. |
| Conversão direta de colunas numéricas e IDs sem tratar células vazias (`NaN`). | Erro de conversão (`ValueError: cannot convert float NaN to integer`) interrompendo a inserção. | Aplicada verificação `pd.notna()` em todos os campos numéricos e de chave antes da conversão de tipo. |
| Ordem das colunas no `INSERT` de `entradas_mercadoria` divergente da estrutura corrigida. | Desalinhamento de valores ou erro de tipo ao inserir `ordem_compra`. | Ajustada a ordem dos campos no comando SQL `INSERT` para corresponder exatamente aos parâmetros passados. |

## Tratamentos aplicados aos dados

- **Datas:** Conversão do formato serial numérico do Excel para o tipo `DATE` do SQL através da função `excel_para_data()` (base `1899-12-30`).
- **Textos:** Remoção de espaços em branco excedentes nas extremidades utilizando `.strip()`.
- **Valores Nulos (`NaN`):** Substituição de células vazias por `None` (para colunas que aceitam `NULL`) ou `0` (para quantidades e valores padrão).
- **Cálculo Derivado:** Cálculo automático de `qtde_pendente` (`qtde_pedida - qtde_entregue`) durante a importação de `pedido_compra`.

## Conferência final

| Tabela | Linhas na planilha | Linhas no banco |
| --- | --- | --- |
| fornecedor | *(conferir no Excel)* | *(rodar SELECT COUNT(*))* |
| produtos_filial | *(conferir no Excel)* | *(rodar SELECT COUNT(*))* |
| pedido_compra | *(conferir no Excel)* | *(rodar SELECT COUNT(*))* |
| entradas_mercadoria | *(conferir no Excel)* | *(rodar SELECT COUNT(*))* |
| venda | *(conferir no Excel)* | *(rodar SELECT COUNT(*))* |