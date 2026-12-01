"""Importa dados/base_teste.xlsx para PostgreSQL ou MySQL.

Trabalho de Integracao de Dados (ADS242N01)
Dupla: Marley Vinicius Pereira Catarino e Eliandra de Souza Vasconcelos

Uso (PowerShell):
    $env:DB_DIALECT="postgres"; $env:DB_PASSWORD="postgres"; python scripts/importar.py
    $env:DB_DIALECT="mysql";    $env:DB_PASSWORD="root";     python scripts/importar.py

Variaveis de ambiente:
    DB_DIALECT    postgres (padrao) ou mysql
    DB_HOST       padrao localhost
    DB_PORT       padrao 5432 (PostgreSQL) ou 3306 (MySQL)
    DB_NAME       padrao base_teste
    DB_USER       padrao postgres ou root
    DB_PASSWORD   senha do banco (nao deixar senha real no codigo)
    ARQUIVO_XLSX  padrao dados/base_teste.xlsx

O script nao corrige inconsistencias de negocio: ele apenas carrega os dados e
confere as contagens. As divergencias sao demonstradas em sql/04_validacao.sql.
"""

import csv
import os
import re
import sys
from datetime import date, datetime, time, timedelta

import pandas as pd

DIALETO = os.getenv("DB_DIALECT", "postgres").strip().lower()
if DIALETO not in ("postgres", "mysql"):
    sys.exit("DB_DIALECT invalido: use 'postgres' ou 'mysql'.")

if DIALETO == "postgres":
    import psycopg2
else:
    import pymysql

PADROES = {
    "postgres": {"port": 5432, "user": "postgres", "password": "postgres"},
    "mysql": {"port": 3306, "user": "root", "password": "root"},
}

ARQUIVO = os.getenv("ARQUIVO_XLSX", os.path.join("dados", "base_teste.xlsx"))
ARQUIVO_REJEITADOS = "importacao_rejeitados.csv"

DB = {
    "host": os.getenv("DB_HOST", "localhost"),
    "port": int(os.getenv("DB_PORT", str(PADROES[DIALETO]["port"]))),
    "database": os.getenv("DB_NAME", "base_teste"),
    "user": os.getenv("DB_USER", PADROES[DIALETO]["user"]),
    "password": os.getenv("DB_PASSWORD", PADROES[DIALETO]["password"]),
}

TABELAS = [
    "fornecedor",
    "produtos_filial",
    "pedido_compra",
    "entradas_mercadoria",
    "venda",
]


def tabela(nome):
    """No PostgreSQL as tabelas ficam no schema public; no MySQL nao ha schema."""
    return f"public.{nome}" if DIALETO == "postgres" else nome


def upsert(colunas_pk):
    """Trecho SQL que torna a carga idempotente em cada SGBD."""
    if DIALETO == "postgres":
        return f"ON CONFLICT ({', '.join(colunas_pk)}) DO NOTHING"
    return f"ON DUPLICATE KEY UPDATE {colunas_pk[0]} = {colunas_pk[0]}"


def ler_aba(nome):
    """Le a aba por nome de coluna, descartando linhas/colunas vazias do Excel."""
    df = pd.read_excel(ARQUIVO, sheet_name=nome, dtype=str)
    df = df.dropna(how="all")
    df = df.loc[:, [c for c in df.columns if not str(c).startswith("Unnamed")]]
    df.columns = [str(c).strip().lower() for c in df.columns]
    return df


def texto(valor):
    if valor is None or pd.isna(valor):
        return None
    valor = str(valor).strip()
    return valor or None


def numero(valor):
    """Converte numeros do Excel, aceitando virgula decimal e separador de milhar."""
    if valor is None or pd.isna(valor):
        return None
    if isinstance(valor, (int, float)) and not isinstance(valor, bool):
        return float(valor)
    bruto = str(valor).strip()
    if not bruto:
        return None
    if "," in bruto:
        bruto = bruto.replace(".", "").replace(",", ".")
    return float(bruto)


def inteiro(valor):
    convertido = numero(valor)
    if convertido is None:
        return None
    if convertido != int(convertido):
        raise ValueError(f"valor nao inteiro: {valor!r}")
    return int(convertido)


def id_fornecedor(valor):
    """Normaliza 'F8' (planilha) para 8 (inteiro usado pelas FKs)."""
    if valor is None or pd.isna(valor):
        return None
    bruto = str(valor).strip().upper()
    if bruto.startswith("F"):
        bruto = bruto[1:]
    if not bruto:
        return None
    return inteiro(bruto)


def data(valor):
    """Aceita datetime/date, serial do Excel, AAAA-MM-DD e DD/MM/AAAA."""
    if valor is None or pd.isna(valor):
        return None
    if isinstance(valor, datetime):
        return valor.date()
    if isinstance(valor, date):
        return valor
    if isinstance(valor, (int, float)) and not isinstance(valor, bool):
        return (datetime(1899, 12, 30) + timedelta(days=float(valor))).date()

    bruto = str(valor).strip()
    if not bruto:
        return None
    if re.fullmatch(r"\d+(\.\d+)?", bruto):
        return (datetime(1899, 12, 30) + timedelta(days=float(bruto))).date()

    candidato = bruto[:10]
    for formato in ("%Y-%m-%d", "%d/%m/%Y", "%Y/%m/%d", "%d-%m-%Y"):
        try:
            return datetime.strptime(candidato, formato).date()
        except ValueError:
            continue
    raise ValueError(f"data invalida: {valor!r}")


def hora(valor):
    """Devolve HH:MM:SS; vazio vira o default '00:00:00' da PK de venda."""
    if valor is None or pd.isna(valor):
        return "00:00:00"
    if isinstance(valor, datetime):
        return valor.strftime("%H:%M:%S")
    if isinstance(valor, time):
        return valor.strftime("%H:%M:%S")

    bruto = str(valor).strip()
    casamento = re.search(r"(\d{1,2}):(\d{2})(?::(\d{2}))?", bruto)
    if casamento:
        return f"{int(casamento.group(1)):02d}:{casamento.group(2)}:{casamento.group(3) or '00'}"
    if re.fullmatch(r"0?\.\d+", bruto):
        segundos = round(float(bruto) * 86400)
        return f"{segundos // 3600:02d}:{segundos % 3600 // 60:02d}:{segundos % 60:02d}"
    raise ValueError(f"horario invalido: {valor!r}")


def coluna(linha, *nomes):
    for nome in nomes:
        if nome in linha.index:
            return linha[nome]
    raise KeyError(f"coluna ausente: {', '.join(nomes)}")


def obrigatorio(valor, nome):
    if valor is None:
        raise ValueError(f"{nome} vazio")
    return valor


def executar_linha(cur, sql, parametros, rotulo, rejeitados):
    """Executa uma linha em SAVEPOINT: erro em uma linha nao derruba as demais."""
    cur.execute("SAVEPOINT sp_linha")
    try:
        cur.execute(sql, parametros)
        quantidade = cur.rowcount
        cur.execute("RELEASE SAVEPOINT sp_linha")
        return 1 if quantidade and quantidade > 0 else 0
    except Exception as exc:  # noqa: BLE001 - registra qualquer erro da linha
        cur.execute("ROLLBACK TO SAVEPOINT sp_linha")
        cur.execute("RELEASE SAVEPOINT sp_linha")
        rejeitados.append((rotulo, str(exc).strip()))
        return 0


def carregar(cur, nome, aba, colunas_pk, sql, montar, rejeitados):
    df = ler_aba(aba)
    inseridas = 0
    for indice, linha in df.iterrows():
        rotulo = f"{nome} linha {indice + 2}"
        try:
            parametros = montar(linha)
        except Exception as exc:  # noqa: BLE001
            rejeitados.append((rotulo, f"dado invalido: {exc}"))
            continue
        inseridas += executar_linha(
            cur, sql, parametros, rotulo, rejeitados
        )
    cur.execute(f"SELECT COUNT(*) FROM {tabela(nome)}")
    no_banco = cur.fetchone()[0]
    return len(df), inseridas, no_banco


def conectar():
    if DIALETO == "postgres":
        return psycopg2.connect(
            host=DB["host"],
            port=DB["port"],
            dbname=DB["database"],
            user=DB["user"],
            password=DB["password"],
            connect_timeout=10,
        )
    return pymysql.connect(
        host=DB["host"],
        port=DB["port"],
        database=DB["database"],
        user=DB["user"],
        password=DB["password"],
        charset="utf8mb4",
        connect_timeout=10,
        autocommit=False,
    )


def sql_fornecedor():
    return f"""
        INSERT INTO {tabela('fornecedor')} (idfornecedor, razao_social)
        VALUES (%s, %s)
        {upsert(['idfornecedor'])}
    """


def sql_produtos():
    return f"""
        INSERT INTO {tabela('produtos_filial')}
            (filial_id, produto_id, descricao, estoque,
             preco_unitario, preco_compra, preco_venda, idfornecedor)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
        {upsert(['filial_id', 'produto_id'])}
    """


def sql_pedidos():
    return f"""
        INSERT INTO {tabela('pedido_compra')}
            (pedido_id, data_pedido, item, produto_id, descricao_produto,
             ordem_compra, qtde_pedida, filial_id, data_entrega,
             qtde_entregue, qtde_pendente, preco_compra, fornecedor_id)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
        {upsert(['pedido_id', 'produto_id', 'item'])}
    """


def sql_entradas():
    return f"""
        INSERT INTO {tabela('entradas_mercadoria')}
            (data_entrada, nro_nfe, item, produto_id, descricao_produto,
             ordem_compra, qtde_recebida, filial_id, custo_unitario)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
        {upsert(['ordem_compra', 'item', 'produto_id', 'nro_nfe'])}
    """


def sql_vendas():
    return f"""
        INSERT INTO {tabela('venda')}
            (venda_id, data_emissao, horariomov, produto_id,
             qtde_vendida, valor_unitario, filial_id, item, unidade_medida)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
        {upsert(['filial_id', 'venda_id', 'data_emissao', 'produto_id', 'item', 'horariomov'])}
    """


def montar_fornecedor(linha):
    return (
        obrigatorio(id_fornecedor(coluna(linha, "idfornecedor", "idforncedor", "fornecedor_id")), "idfornecedor"),
        obrigatorio(texto(coluna(linha, "razao_social")), "razao_social"),
    )


def montar_produto(linha):
    return (
        obrigatorio(inteiro(coluna(linha, "filial_id")), "filial_id"),
        obrigatorio(texto(coluna(linha, "idproduto", "produto_id")), "produto_id"),
        obrigatorio(texto(coluna(linha, "descricao", "decricao")), "descricao"),
        numero(coluna(linha, "estoque")) or 0,
        numero(coluna(linha, "preco_unitario")) or 0,
        numero(coluna(linha, "preco_compra")) or 0,
        numero(coluna(linha, "preco_venda")) or 0,
        id_fornecedor(coluna(linha, "idfornecedor", "idfonecedor")),
    )


def montar_pedido(linha):
    quantidade_pedida = numero(coluna(linha, "qtde_pedida"))
    quantidade_entregue = numero(coluna(linha, "qtde_entregue")) or 0
    return (
        obrigatorio(inteiro(coluna(linha, "pedido_id")), "pedido_id"),
        data(coluna(linha, "data_pedido")),
        obrigatorio(inteiro(coluna(linha, "item")), "item"),
        obrigatorio(texto(coluna(linha, "produto_id")), "produto_id"),
        texto(coluna(linha, "descricao_produto")),
        obrigatorio(inteiro(coluna(linha, "ordem_compra")), "ordem_compra"),
        quantidade_pedida,
        inteiro(coluna(linha, "filial_id")),
        data(coluna(linha, "data_entrega")),
        quantidade_entregue,
        (quantidade_pedida or 0) - quantidade_entregue,
        numero(coluna(linha, "preco_compra")) or 0,
        id_fornecedor(coluna(linha, "fornecedor_id")),
    )


def montar_entrada(linha):
    return (
        data(coluna(linha, "data_entrada")),
        obrigatorio(texto(coluna(linha, "nro_nfe")), "nro_nfe"),
        obrigatorio(inteiro(coluna(linha, "item")), "item"),
        obrigatorio(texto(coluna(linha, "produto_id")), "produto_id"),
        texto(coluna(linha, "descricao_produto")),
        obrigatorio(inteiro(coluna(linha, "ordem_compra")), "ordem_compra"),
        numero(coluna(linha, "qtde_recebida")),
        inteiro(coluna(linha, "filial_id")),
        numero(coluna(linha, "custo_unitario")) or 0,
    )


def montar_venda(linha):
    return (
        obrigatorio(inteiro(coluna(linha, "venda_id")), "venda_id"),
        obrigatorio(data(coluna(linha, "data_emissao")), "data_emissao"),
        hora(coluna(linha, "horariomov")),
        obrigatorio(texto(coluna(linha, "produto_id")), "produto_id"),
        numero(coluna(linha, "qtde_vendida")),
        numero(coluna(linha, "valor_unitario")) or 0,
        obrigatorio(inteiro(coluna(linha, "filial_id")), "filial_id"),
        inteiro(coluna(linha, "item")) or 0,
        texto(coluna(linha, "unidade_medida")),
    )


def ajustar_sequencia(cur):
    if DIALETO != "postgres":
        return
    cur.execute(
        """
        SELECT setval(
            pg_get_serial_sequence('public.fornecedor', 'idfornecedor'),
            GREATEST((SELECT COALESCE(MAX(idfornecedor), 0) FROM public.fornecedor), 20),
            true
        )
        """
    )


def main():
    if not os.path.exists(ARQUIVO):
        sys.exit(f"Arquivo nao encontrado: {ARQUIVO}")

    rotulo = "PostgreSQL" if DIALETO == "postgres" else "MySQL"
    print(f"Planilha: {ARQUIVO}")
    print(f"Banco: {rotulo} {DB['user']}@{DB['host']}:{DB['port']}/{DB['database']}\n")

    try:
        conexao = conectar()
    except Exception as exc:  # noqa: BLE001
        sys.exit(f"Falha ao conectar no {rotulo}: {exc}")

    rejeitados = []
    resultado = {}
    try:
        cur = conexao.cursor()
        etapas = [
            ("fornecedor", montar_fornecedor, sql_fornecedor, ["idfornecedor"]),
            ("produtos_filial", montar_produto, sql_produtos, ["filial_id", "produto_id"]),
            ("pedido_compra", montar_pedido, sql_pedidos, ["pedido_id", "produto_id", "item"]),
            ("entradas_mercadoria", montar_entrada, sql_entradas, ["ordem_compra", "item", "produto_id", "nro_nfe"]),
            ("venda", montar_venda, sql_vendas, ["filial_id", "venda_id", "data_emissao", "produto_id", "item", "horariomov"]),
        ]
        for nome, montar, gerar_sql, pk in etapas:
            print(f"Importando {nome}...")
            planilha, inseridas, no_banco = carregar(
                cur, nome, nome, pk, gerar_sql(), montar, rejeitados
            )
            resultado[nome] = (planilha, inseridas, no_banco)
            print(f"  planilha={planilha} inseridas_agora={inseridas} no_banco={no_banco}")

        ajustar_sequencia(cur)
        conexao.commit()
    except Exception as exc:  # noqa: BLE001
        conexao.rollback()
        sys.exit(f"Erro durante a importacao: {exc}")
    finally:
        try:
            cur.close()
        except Exception:  # noqa: BLE001
            pass
        try:
            conexao.close()
        except Exception:  # noqa: BLE001
            pass

    print("\nConferencia final:")
    divergentes = []
    for nome, (planilha, _, no_banco) in resultado.items():
        marca = "OK" if planilha == no_banco else "DIVERGENTE"
        if planilha != no_banco:
            divergentes.append(nome)
        print(f"  {nome:<22} planilha={planilha:<3} banco={no_banco:<3} {marca}")

    if rejeitados:
        with open(ARQUIVO_REJEITADOS, "w", newline="", encoding="utf-8") as arquivo:
            escritor = csv.writer(arquivo)
            escritor.writerow(["tabela", "linha_na_planilha", "motivo"])
            escritor.writerows(rejeitados)
        print(f"\nLinhas rejeitadas: {len(rejeitados)} (ver {ARQUIVO_REJEITADOS})")
    else:
        print("\nNenhuma linha rejeitada.")

    if rejeitados or divergentes:
        print("Importacao concluida com pendencias.")
        sys.exit(1)

    print("Importacao concluida: todas as tabelas conferem com a planilha.")


if __name__ == "__main__":
    main()
