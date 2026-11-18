-- =====================================================================
-- 00 - Importação da planilha INEP para o PostgreSQL (banco "inep")
-- Executado com o DuckDB CLI (https://duckdb.org), pois o DBeaver
-- Community não lê .xlsx. Pré-requisitos:
--   1) banco criado no PostgreSQL:  CREATE DATABASE inep;
--   2) variável de ambiente PGPASSWORD com a senha do usuário postgres
--   3) rodar a partir da raiz do repositório:
--        duckdb trabalho.duckdb -f sql/00_importacao_duckdb.sql
-- =====================================================================
INSTALL excel;    LOAD excel;
INSTALL postgres; LOAD postgres;

-- 1. Lê a aba INEP2012_2022 inteira como texto (evita inferência errada de tipos)
CREATE OR REPLACE TABLE raw AS
SELECT * FROM read_xlsx('dados/INEP_Censo_PR_2012_2022.xlsx', all_varchar = true);

-- 2. Perfil de cada coluna: quantos valores não numéricos e quantos fracionários
CREATE OR REPLACE TABLE perfil AS
SELECT name,
       count(v) FILTER (WHERE trim(v) <> '' AND try_cast(v AS DOUBLE) IS NULL) AS nao_numericos,
       count(v) FILTER (WHERE try_cast(v AS DOUBLE) <> floor(try_cast(v AS DOUBLE))) AS fracionarios
FROM (UNPIVOT raw ON COLUMNS(*) INTO NAME name VALUE v)
GROUP BY name;

-- 3. Regra de tipos: texto -> VARCHAR; percentuais (PER_*) -> DOUBLE; demais -> BIGINT
--    (colunas inteiramente vazias também viram BIGINT)
CREATE OR REPLACE TABLE tipos AS
SELECT d.column_name AS col,
       CASE WHEN p.nao_numericos > 0 THEN 'VARCHAR'
            WHEN p.fracionarios > 0 OR d.column_name LIKE 'PER_%' THEN 'DOUBLE'
            ELSE 'BIGINT' END AS tipo
FROM (DESCRIBE raw) d
LEFT JOIN perfil p ON p.name = d.column_name;

SET VARIABLE sel = (
  SELECT string_agg(format('CAST(NULLIF(trim("{}"), '''') AS {}) AS {}', col, tipo, lower(col)), ', ')
  FROM tipos);

-- 4. Grava no PostgreSQL. Linhas sem NU_ANO_CENSO (11.355 linhas vazias da planilha,
--    que só continham fórmulas de percentual) são descartadas.
ATTACH 'host=localhost port=5432 dbname=inep user=postgres' AS pg (TYPE postgres);
DROP TABLE IF EXISTS pg.public.censo_pr_2012_2022;
CREATE TABLE pg.public.censo_pr_2012_2022 AS
FROM query('SELECT ' || getvariable('sel') || ' FROM raw WHERE NU_ANO_CENSO IS NOT NULL');

-- Resultado esperado: 26.968 linhas, 231 colunas, anos 2012 a 2022
-- Próximos passos (no PostgreSQL/DBeaver): 00b_ajustes_dicionario.sql e
-- 00c_comentarios_dicionario.sql, que alinham a tabela ao dicionário do INEP.
SELECT nu_ano_censo, count(*) FROM pg.public.censo_pr_2012_2022 GROUP BY 1 ORDER BY 1;
