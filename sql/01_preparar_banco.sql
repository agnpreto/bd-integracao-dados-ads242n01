-- ============================================================
-- DDL — PostgreSQL 18
-- Schema derivado do arquivo dados/base_teste.xlsx (5 abas).
-- FKs criadas como NOT VALID após o load, porque a base de
-- teste contém inconsistências intencionais (vendas P21–P28 e
-- filiais 2/3 sem cadastro em produtos_filial; ver Parte 4).
-- ============================================================

DROP TABLE IF EXISTS venda CASCADE;
DROP TABLE IF EXISTS entradas_mercadoria CASCADE;
DROP TABLE IF EXISTS pedido_compra CASCADE;
DROP TABLE IF EXISTS produtos_filial CASCADE;
DROP TABLE IF EXISTS fornecedor CASCADE;

CREATE TABLE fornecedor (
    idfornecedor  VARCHAR(10)  PRIMARY KEY,
    razao_social  VARCHAR(120) NOT NULL
);

CREATE TABLE produtos_filial (
    filial_id       INTEGER       NOT NULL,
    produto_id      VARCHAR(20)   NOT NULL,
    descricao       VARCHAR(200)  NOT NULL,
    estoque         INTEGER,
    preco_unitario  NUMERIC(12,2),
    preco_compra    NUMERIC(12,2),
    preco_venda     NUMERIC(12,2),
    idfornecedor    VARCHAR(10),
    PRIMARY KEY (filial_id, produto_id)
);

CREATE TABLE pedido_compra (
    pedido_id         INTEGER       NOT NULL,
    item              INTEGER       NOT NULL,
    data_pedido       DATE          NOT NULL,
    produto_id        VARCHAR(20)   NOT NULL,
    descricao_produto VARCHAR(200),
    ordem_compra      INTEGER,
    qtde_pedida       NUMERIC(12,3) NOT NULL,
    filial_id         INTEGER       NOT NULL,
    data_entrega      DATE,
    qtde_entregue     NUMERIC(12,3) DEFAULT 0,
    preco_compra      NUMERIC(12,2),
    fornecedor_id     VARCHAR(10),
    PRIMARY KEY (pedido_id, item)
);

CREATE TABLE entradas_mercadoria (
    nro_nfe           VARCHAR(20)   NOT NULL,
    item              INTEGER       NOT NULL,
    data_entrada      DATE          NOT NULL,
    produto_id        VARCHAR(20)   NOT NULL,
    descricao_produto VARCHAR(200),
    ordem_compra      INTEGER,
    qtde_recebida     NUMERIC(12,3) NOT NULL,
    filial_id         INTEGER       NOT NULL,
    custo_unitario    NUMERIC(12,2),
    PRIMARY KEY (nro_nfe, item)
);

CREATE TABLE venda (
    venda_id         INTEGER PRIMARY KEY,
    data_emissao     DATE          NOT NULL,
    horariomov       TIME          NOT NULL,
    produto_id       VARCHAR(20)   NOT NULL,
    qtde_vendida     NUMERIC(12,3) NOT NULL,
    valor_unitario   NUMERIC(12,2) NOT NULL,
    filial_id        INTEGER       NOT NULL,
    item             INTEGER       NOT NULL,
    unidade_medida   VARCHAR(10)   NOT NULL
);


-- Carga real da planilha: 122 linhas
INSERT INTO fornecedor (idfornecedor, razao_social) VALUES
('F1', 'Fornecedor 1 LTDA'),
('F2', 'Fornecedor 2 LTDA'),
('F3', 'Fornecedor 3 LTDA'),
('F4', 'Fornecedor 4 LTDA'),
('F5', 'Fornecedor 5 LTDA'),
('F6', 'Fornecedor 6 LTDA'),
('F7', 'Fornecedor 7 LTDA'),
('F8', 'Fornecedor 8 LTDA'),
('F9', 'Fornecedor 9 LTDA'),
('F10', 'Fornecedor 10 LTDA'),
('F11', 'Fornecedor 11 LTDA'),
('F12', 'Fornecedor 12 LTDA'),
('F13', 'Fornecedor 13 LTDA'),
('F14', 'Fornecedor 14 LTDA'),
('F15', 'Fornecedor 15 LTDA'),
('F16', 'Fornecedor 16 LTDA'),
('F17', 'Fornecedor 17 LTDA'),
('F18', 'Fornecedor 18 LTDA'),
('F19', 'Fornecedor 19 LTDA'),
('F20', 'Fornecedor 20 LTDA');

INSERT INTO produtos_filial (filial_id, produto_id, descricao, estoque, preco_unitario, preco_compra, preco_venda, idfornecedor) VALUES
(1, 'P1', 'Produto 1', 88, 42.65, 144.13, 40.79, 'F8'),
(1, 'P2', 'Produto 2', 28, 79.52, 103.56, 174.18, 'F9'),
(1, 'P3', 'Produto 3', 40, 119.5, 24.14, 60.69, 'F10'),
(1, 'P4', 'Produto 4', 73, 89.67, 7.75, 226.5, 'F11'),
(1, 'P5', 'Produto 5', 97, 135.99, 36.18, 89.92, 'F12'),
(1, 'P6', 'Produto 6', 38, 161.31, 55.37, 95.6, 'F13'),
(1, 'P7', 'Produto 7', 131, 153.82, 14.04, 46.64, 'F7'),
(1, 'P8', 'Produto 8', 71, 140.57, 149.5, 95.28, 'F17'),
(1, 'P9', 'Produto 9', 2, 30.88, 137, 164.32, 'F18'),
(1, 'P10', 'Produto 10', 38, 115.71, 27.77, 87.7, 'F19'),
(1, 'P11', 'Produto 11', 154, 147.99, 29.39, 44.95, 'F1'),
(1, 'P12', 'Produto 12', 78, 32.47, 64.63, 276.58, 'F2'),
(1, 'P13', 'Produto 13', 79, 194.04, 58.3, 99.05, 'F3'),
(1, 'P14', 'Produto 14', 9, 199.56, 56.8, 80.74, 'F4'),
(1, 'P15', 'Produto 15', 131, 101.15, 107.6, 29.24, 'F5'),
(1, 'P16', 'Produto 16', 177, 24.64, 75.94, 278.88, 'F6'),
(1, 'P17', 'Produto 17', 105, 195.63, 126.25, 183.92, 'F7'),
(1, 'P18', 'Produto 18', 198, 162.2, 134.12, 105.61, 'F18'),
(1, 'P19', 'Produto 19', 148, 184.36, 121.69, 234.58, 'F19'),
(1, 'P20', 'Produto 20', 196, 52.04, 124.87, 157.93, 'F20');

INSERT INTO pedido_compra (pedido_id, data_pedido, item, produto_id, descricao_produto, ordem_compra, qtde_pedida, filial_id, data_entrega, qtde_entregue, preco_compra, fornecedor_id) VALUES
(1, '2025-01-02', 1, 'P1', 'Produto 1', 1, 96, 1, '2025-02-27', 10, 46.67, 'F1'),
(2, '2025-01-07', 1, 'P2', 'Produto 2', 2, 14, 1, '2025-01-07', 7, 77.32, 'F2'),
(3, '2025-01-05', 1, 'P3', 'Produto 3', 3, 12, 1, '2025-01-03', 2, 47.82, 'F3'),
(4, '2025-01-22', 1, 'P4', 'Produto 4', 4, 27, 1, '2025-01-28', 3, 49.57, 'F4'),
(5, '2025-01-28', 1, 'P5', 'Produto 5', 5, 35, 1, '2025-02-28', 12, 57.18, 'F5'),
(6, '2025-02-22', 1, 'P6', 'Produto 6', 6, 98, 1, '2025-01-05', 55, 59.96, 'F6'),
(7, '2025-03-01', 1, 'P7', 'Produto 7', 7, 34, 1, '2025-02-01', 29, 49.22, 'F7'),
(8, '2025-02-02', 1, 'P8', 'Produto 8', 8, 29, 1, '2025-02-14', 24, 35.88, 'F8'),
(9, '2025-01-15', 1, 'P9', 'Produto 9', 9, 57, 1, '2025-01-28', 34, 28.48, 'F9'),
(10, '2025-01-09', 1, 'P10', 'Produto 10', 10, 49, 1, '2025-02-09', 4, 42.86, 'F10'),
(11, '2025-02-22', 1, 'P11', 'Produto 11', 11, 24, 1, '2025-01-08', 12, 14.82, 'F11'),
(12, '2025-02-25', 1, 'P12', 'Produto 12', 12, 91, 1, '2025-02-20', 48, 6.92, 'F12'),
(13, '2025-02-23', 1, 'P13', 'Produto 13', 13, 99, 1, '2025-02-02', 91, 65.44, 'F13'),
(14, '2025-01-21', 1, 'P14', 'Produto 14', 14, 96, 1, '2025-01-01', 27, 21.91, 'F14'),
(15, '2025-02-04', 1, 'P15', 'Produto 15', 15, 45, 1, '2025-01-04', 1, 85.04, 'F15'),
(16, '2025-02-27', 1, 'P16', 'Produto 16', 16, 84, 1, '2025-01-14', 51, 64.17, 'F16'),
(17, '2025-01-08', 1, 'P17', 'Produto 17', 17, 22, 1, '2025-01-19', 7, 74.55, 'F17'),
(18, '2025-02-17', 1, 'P18', 'Produto 18', 18, 63, 1, '2025-01-02', 17, 24.94, 'F18'),
(19, '2025-02-19', 1, 'P19', 'Produto 19', 0, 20, 1, '2025-01-08', 0, 22.21, 'F19'),
(20, '2025-02-10', 1, 'P20', 'Produto 20', 0, 25, 1, '2025-01-15', 0, 38.51, 'F20'),
(21, '2025-02-25', 1, 'P12', 'Produto 12', 0, 12, 1, '2025-02-20', 0, 6.92, 'F12'),
(22, '2025-02-23', 1, 'P13', 'Produto 13', 0, 4, 1, '2025-02-02', 0, 65.44, 'F13'),
(23, '2025-01-21', 1, 'P14', 'Produto 14', 0, 6, 1, '2025-01-01', 0, 21.91, 'F14'),
(24, '2025-02-04', 1, 'P15', 'Produto 15', 0, 8, 1, '2025-01-04', 0, 85.04, 'F15'),
(25, '2025-02-27', 1, 'P16', 'Produto 16', 0, 9, 1, '2025-01-14', 0, 64.17, 'F16'),
(26, '2025-01-08', 1, 'P17', 'Produto 17', 0, 4, 1, '2025-01-19', 0, 74.55, 'F17'),
(27, '2025-02-17', 1, 'P18', 'Produto 18', 0, 3, 1, '2025-01-02', 0, 24.94, 'F18'),
(28, '2025-02-19', 1, 'P19', 'Produto 19', 0, 3, 1, '2025-01-08', 0, 22.21, 'F19'),
(29, '2025-02-10', 1, 'P20', 'Produto 20', 0, 2, 1, '2025-01-15', 0, 38.51, 'F20');

INSERT INTO entradas_mercadoria (data_entrada, nro_nfe, item, produto_id, descricao_produto, ordem_compra, qtde_recebida, filial_id, custo_unitario) VALUES
('2025-02-27', 'NFE1', 1, 'P1', 'Produto 1', 1, 77, 1, 84.35),
('2025-01-20', 'NFE2', 1, 'P2', 'Produto 2', 2, 64, 1, 16.66),
('2025-02-18', 'NFE3', 1, 'P3', 'Produto 3', 3, 88, 1, 90.36),
('2025-02-12', 'NFE4', 1, 'P4', 'Produto 4', 4, 4, 1, 84.68),
('2025-02-19', 'NFE5', 1, 'P5', 'Produto 5', 5, 95, 1, 98.99),
('2025-02-08', 'NFE6', 1, 'P6', 'Produto 6', 6, 41, 1, 90.29),
('2025-01-03', 'NFE7', 1, 'P7', 'Produto 7', 7, 75, 1, 27.22),
('2025-02-21', 'NFE8', 1, 'P8', 'Produto 8', 8, 25, 1, 71.1),
('2025-02-13', 'NFE9', 1, 'P9', 'Produto 9', 9, 57, 1, 19.55),
('2025-03-01', 'NFE10', 1, 'P10', 'Produto 10', 10, 7, 1, 54.39),
('2025-01-23', 'NFE11', 1, 'P11', 'Produto 11', 11, 85, 1, 91.89),
('2025-01-02', 'NFE12', 1, 'P12', 'Produto 12', 12, 12, 1, 38.53),
('2025-02-20', 'NFE13', 1, 'P13', 'Produto 13', 13, 7, 1, 60.86),
('2025-01-10', 'NFE14', 1, 'P14', 'Produto 14', 14, 92, 1, 38.48),
('2025-01-13', 'NFE15', 1, 'P15', 'Produto 15', 15, 68, 1, 95.58),
('2025-01-22', 'NFE16', 1, 'P16', 'Produto 16', 16, 89, 1, 39.46),
('2025-02-24', 'NFE17', 1, 'P17', 'Produto 17', 17, 10, 1, 10.32),
('2025-01-31', 'NFE18', 1, 'P18', 'Produto 18', 18, 48, 1, 62.56),
('2025-02-13', 'NFE19', 1, 'P19', 'Produto 19', 19, 64, 1, 84.54),
('2025-01-01', 'NFE20', 1, 'P20', 'Produto 20', 20, 6, 1, 65.7);

INSERT INTO venda (venda_id, data_emissao, horariomov, produto_id, qtde_vendida, valor_unitario, filial_id, item, unidade_medida) VALUES
(1, '2025-01-11', '08:00:00', 'P1', 5, 78.93, 1, 1, 'UN'),
(2, '2025-03-02', '08:00:00', 'P2', 7, 92.96, 1, 1, 'UN'),
(3, '2025-01-28', '08:00:00', 'P3', 9, 197.61, 1, 1, 'UN'),
(4, '2025-01-10', '08:00:00', 'P4', 38.6, 139.71, 1, 1, 'UN'),
(5, '2025-01-11', '08:00:00', 'P5', 3, 126.79, 1, 1, 'UN'),
(6, '2025-01-24', '08:00:00', 'P6', 2, 36.83, 1, 1, 'UN'),
(7, '2025-02-22', '08:00:00', 'P7', 5, 40.75, 1, 1, 'UN'),
(8, '2025-01-26', '08:00:00', 'P8', 20.04, 51.37, 1, 1, 'UN'),
(9, '2025-01-17', '08:00:00', 'P9', 6, 172.55, 1, 1, 'UN'),
(10, '2025-01-03', '08:00:00', 'P10', 90, 44.22, 1, 1, 'UN'),
(11, '2025-01-08', '08:00:00', 'P11', 6, 190.37, 1, 1, 'UN'),
(12, '2025-01-21', '08:00:00', 'P12', 2.86, 136.4, 1, 1, 'UN'),
(13, '2025-01-24', '08:00:00', 'P13', 13, 61.85, 1, 1, 'UN'),
(14, '2025-02-07', '08:00:00', 'P14', 53, 106.3, 1, 1, 'UN'),
(15, '2025-02-20', '08:00:00', 'P15', 27, 43.4, 1, 1, 'UN'),
(16, '2025-02-17', '08:00:00', 'P16', 37.11, 14.41, 1, 1, 'UN'),
(17, '2025-02-22', '08:00:00', 'P17', 3, 139.8, 1, 1, 'UN'),
(18, '2025-02-18', '08:00:00', 'P18', 5, 185.23, 1, 1, 'UN'),
(19, '2025-02-20', '08:00:00', 'P19', 10, 182.51, 1, 1, 'UN'),
(20, '2025-02-28', '08:00:00', 'P20', 2, 68.54, 1, 1, 'UN'),
(21, '2025-01-24', '08:00:00', 'P21', 25, 61.85, 1, 1, 'UN'),
(22, '2025-02-07', '08:00:00', 'P22', 6, 106.3, 1, 1, 'UN'),
(23, '2025-02-20', '08:00:00', 'P23', 7, 43.4, 1, 1, 'UN'),
(24, '2025-02-17', '08:00:00', 'P24', 4, 14.41, 1, 1, 'UN'),
(25, '2025-02-22', '08:00:00', 'P25', 8, 139.8, 1, 1, 'UN'),
(26, '2025-02-18', '08:00:00', 'P26', 3.11, 185.23, 1, 1, 'UN'),
(27, '2025-02-20', '08:00:00', 'P27', 3, 182.51, 2, 1, 'UN'),
(28, '2025-03-28', '08:00:00', 'P28', 6, 68.54, 3, 1, 'UN'),
(29, '2025-03-17', '08:00:00', 'P24', 5, 14.41, 1, 1, 'UN'),
(30, '2025-03-22', '08:00:00', 'P25', 3, 139.8, 1, 1, 'UN'),
(31, '2025-03-18', '08:00:00', 'P26', 4, 185.23, 1, 1, 'UN'),
(32, '2025-03-20', '08:00:00', 'P27', 2, 182.51, 2, 1, 'UN'),
(33, '2025-03-28', '08:00:00', 'P28', 1, 68.54, 3, 1, 'UN');

-- FKs apos carga; FK de ordem omitida por falta de unicidade no destino.
ALTER TABLE produtos_filial
    ADD CONSTRAINT fk_produtos_filial_fornecedor
    FOREIGN KEY (idfornecedor) REFERENCES fornecedor(idfornecedor) NOT VALID;

ALTER TABLE pedido_compra
    ADD CONSTRAINT fk_pedido_compra_produtos_filial
    FOREIGN KEY (filial_id, produto_id)
    REFERENCES produtos_filial(filial_id, produto_id) NOT VALID;

ALTER TABLE pedido_compra
    ADD CONSTRAINT fk_pedido_compra_fornecedor
    FOREIGN KEY (fornecedor_id) REFERENCES fornecedor(idfornecedor) NOT VALID;



ALTER TABLE entradas_mercadoria
    ADD CONSTRAINT fk_entradas_produtos_filial
    FOREIGN KEY (filial_id, produto_id)
    REFERENCES produtos_filial(filial_id, produto_id) NOT VALID;

ALTER TABLE venda
    ADD CONSTRAINT fk_venda_produtos_filial
    FOREIGN KEY (filial_id, produto_id)
    REFERENCES produtos_filial(filial_id, produto_id) NOT VALID;
