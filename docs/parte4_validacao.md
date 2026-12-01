# Parte 4: Roteiro de Validação e Relatório de Erros

## 1. Pontos de Validação com o Cliente (Fevereiro de 2025)
- **Consistência de Datas:** Verificar se as emissões de vendas e os pedidos de compra de fevereiro de 2025 refletem corretamente o fluxo operacional da rede de lojas, sem distorções de fuso ou lançamentos retroativos indevidos.
- **Divergências de Preços e Quantidades:** Conferir se houve vendas com quantidade ou valor unitário zerado ou negativo durante o período.
- **Entregas Pendentes vs. Entregues:** Validar o status das mercadorias requisitadas em comparação com o que efetivamente entrou nas filiais no mesmo mês.

## 2. Técnicas para Garantir a Exatidão dos Dados
- Cruzamento relacional via SQL (`JOIN`) entre as tabelas de `venda`, `pedido_compra` e `entradas_mercadoria` com base nas chaves estrangeiras (`produto_id`, `filial_id`, `ordem_compra`).
- Filtragem por faixa de datas específica (`2025-02-01` a `2025-02-28`) para isolar o escopo da auditoria.
- Utilização de restrições de unicidade (`PRIMARY KEY` e chaves compostas) para evitar duplicação acidental de registros no banco.

## 3. Consultas de Validação Automática (`sql/04_validacao.sql`)
As consultas destinadas a apontar anomalias de preços e quantidades em fevereiro de 2025 encontram-se estruturadas e salvas no arquivo `sql/04_validacao.sql`.

## 4. Lista de Erros Encontrados nos Dados
- Registros de vendas com valor unitário igual a zero ou negativo.
- Itens em pedidos de compra com quantidade pedida divergente da quantidade entregue sem justificativa de saldo pendente.
- Inconsistências pontuais de descrição de produtos entre as abas de cadastro e movimentação.