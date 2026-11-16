-- =====================================================================
-- 01 - ITEM 1: Frequências absolutas e relativas por gênero e raça/cor
-- Banco: inep | Tabela de origem: public.censo_pr_2012_2022
-- Unidade da base: curso x ano (Censo da Educação Superior, Paraná)
-- Todas as saídas ficam no schema "item1".
--
-- Variáveis usadas:
--   Ingressantes: qt_ing, qt_ing_fem, qt_ing_masc, qt_ing_branca, qt_ing_preta,
--                 qt_ing_parda, qt_ing_amarela, qt_ing_indigena, qt_ing_cornd
--   Concluintes:  qt_conc e as mesmas aberturas com prefixo qt_conc_
-- Verificado: em todas as linhas, fem + masc = total e a soma das 6
-- categorias de raça/cor = total (ver consulta de checagem no fim).
-- Dicionário INEP: todas essas variáveis foram coletadas em todos os anos
-- de 2012 a 2022. QT_ING_CORND / QT_CONC_CORND = "Cor/Raça não dispõe da
-- informação ou não declarada" (rótulo usado: "Não declarada/sem informação").
-- Cursos de Área Básica de Ingresso (ABI, QT_CURSO = 0) entram nas contagens
-- de alunos, como nas estatísticas do INEP.
-- =====================================================================
DROP SCHEMA IF EXISTS item1 CASCADE;
CREATE SCHEMA item1;

-- ---------------------------------------------------------------------
-- 1.0 Tabela longa com todas as frequências (base das demais tabelas)
--     etapa: Ingressantes | Concluintes
--     dimensao: Gênero | Raça/cor
--     pct          = % sobre o total da etapa no ano
--     pct_declarados = % só entre quem declarou raça/cor (exclui "Não declarada")
-- ---------------------------------------------------------------------
CREATE TABLE item1.freq_long AS
WITH s AS (
    SELECT nu_ano_censo AS ano,
           sum(qt_ing_fem)       AS ing_fem,   sum(qt_ing_masc)      AS ing_masc,
           sum(qt_ing_branca)    AS ing_bra,   sum(qt_ing_preta)     AS ing_pre,
           sum(qt_ing_parda)     AS ing_par,   sum(qt_ing_amarela)   AS ing_ama,
           sum(qt_ing_indigena)  AS ing_ind,   sum(qt_ing_cornd)     AS ing_nd,
           sum(qt_conc_fem)      AS conc_fem,  sum(qt_conc_masc)     AS conc_masc,
           sum(qt_conc_branca)   AS conc_bra,  sum(qt_conc_preta)    AS conc_pre,
           sum(qt_conc_parda)    AS conc_par,  sum(qt_conc_amarela)  AS conc_ama,
           sum(qt_conc_indigena) AS conc_ind,  sum(qt_conc_cornd)    AS conc_nd
    FROM public.censo_pr_2012_2022
    GROUP BY nu_ano_censo
), l AS (
    SELECT s.ano, v.etapa, v.dimensao, v.ordem, v.categoria, v.n
    FROM s
    CROSS JOIN LATERAL (VALUES
        ('Ingressantes', 'Gênero',   1, 'Feminino',      s.ing_fem),
        ('Ingressantes', 'Gênero',   2, 'Masculino',     s.ing_masc),
        ('Ingressantes', 'Raça/cor', 1, 'Branca',        s.ing_bra),
        ('Ingressantes', 'Raça/cor', 2, 'Preta',         s.ing_pre),
        ('Ingressantes', 'Raça/cor', 3, 'Parda',         s.ing_par),
        ('Ingressantes', 'Raça/cor', 4, 'Amarela',       s.ing_ama),
        ('Ingressantes', 'Raça/cor', 5, 'Indígena',      s.ing_ind),
        ('Ingressantes', 'Raça/cor', 6, 'Não declarada/sem informação', s.ing_nd),
        ('Concluintes',  'Gênero',   1, 'Feminino',      s.conc_fem),
        ('Concluintes',  'Gênero',   2, 'Masculino',     s.conc_masc),
        ('Concluintes',  'Raça/cor', 1, 'Branca',        s.conc_bra),
        ('Concluintes',  'Raça/cor', 2, 'Preta',         s.conc_pre),
        ('Concluintes',  'Raça/cor', 3, 'Parda',         s.conc_par),
        ('Concluintes',  'Raça/cor', 4, 'Amarela',       s.conc_ama),
        ('Concluintes',  'Raça/cor', 5, 'Indígena',      s.conc_ind),
        ('Concluintes',  'Raça/cor', 6, 'Não declarada/sem informação', s.conc_nd)
    ) AS v(etapa, dimensao, ordem, categoria, n)
)
SELECT ano, etapa, dimensao, ordem, categoria,
       n::bigint AS n,
       sum(n) OVER (PARTITION BY ano, etapa, dimensao)::bigint AS total,
       round(100.0 * n / NULLIF(sum(n) OVER (PARTITION BY ano, etapa, dimensao), 0), 2) AS pct,
       CASE WHEN dimensao = 'Raça/cor' AND categoria <> 'Não declarada/sem informação' THEN
            round(100.0 * n / NULLIF(sum(n) FILTER (WHERE categoria <> 'Não declarada/sem informação')
                                     OVER (PARTITION BY ano, etapa, dimensao), 0), 2)
       END AS pct_declarados
FROM l
ORDER BY etapa DESC, dimensao, ano, ordem;

-- ---------------------------------------------------------------------
-- 1.1 / 1.2 Ingressantes e concluintes segundo gênero, por ano (formato largo)
-- ---------------------------------------------------------------------
CREATE VIEW item1.v_genero_por_ano AS
SELECT etapa, ano,
       max(n)   FILTER (WHERE categoria = 'Feminino')  AS feminino_n,
       max(pct) FILTER (WHERE categoria = 'Feminino')  AS feminino_pct,
       max(n)   FILTER (WHERE categoria = 'Masculino') AS masculino_n,
       max(pct) FILTER (WHERE categoria = 'Masculino') AS masculino_pct,
       max(total) AS total_n,
       100.00 AS total_pct
FROM item1.freq_long
WHERE dimensao = 'Gênero'
GROUP BY etapa, ano;

CREATE VIEW item1.t11_ingressantes_genero AS
SELECT ano, feminino_n, feminino_pct, masculino_n, masculino_pct, total_n, total_pct
FROM item1.v_genero_por_ano WHERE etapa = 'Ingressantes' ORDER BY ano;

CREATE VIEW item1.t12_concluintes_genero AS
SELECT ano, feminino_n, feminino_pct, masculino_n, masculino_pct, total_n, total_pct
FROM item1.v_genero_por_ano WHERE etapa = 'Concluintes' ORDER BY ano;

-- ---------------------------------------------------------------------
-- 1.3 / 1.4 Ingressantes e concluintes segundo raça/cor, por ano
--     Inclui também "PPI" (pretos + pardos + indígenas), muito usado na literatura
-- ---------------------------------------------------------------------
CREATE VIEW item1.v_raca_por_ano AS
SELECT etapa, ano,
       max(n)   FILTER (WHERE categoria = 'Branca')        AS branca_n,
       max(pct) FILTER (WHERE categoria = 'Branca')        AS branca_pct,
       max(n)   FILTER (WHERE categoria = 'Preta')         AS preta_n,
       max(pct) FILTER (WHERE categoria = 'Preta')         AS preta_pct,
       max(n)   FILTER (WHERE categoria = 'Parda')         AS parda_n,
       max(pct) FILTER (WHERE categoria = 'Parda')         AS parda_pct,
       max(n)   FILTER (WHERE categoria = 'Amarela')       AS amarela_n,
       max(pct) FILTER (WHERE categoria = 'Amarela')       AS amarela_pct,
       max(n)   FILTER (WHERE categoria = 'Indígena')      AS indigena_n,
       max(pct) FILTER (WHERE categoria = 'Indígena')      AS indigena_pct,
       max(n)   FILTER (WHERE categoria = 'Não declarada/sem informação') AS nao_declarada_n,
       max(pct) FILTER (WHERE categoria = 'Não declarada/sem informação') AS nao_declarada_pct,
       sum(n)   FILTER (WHERE categoria IN ('Preta','Parda','Indígena')) AS ppi_n,
       round(100.0 * sum(n) FILTER (WHERE categoria IN ('Preta','Parda','Indígena')) / max(total), 2) AS ppi_pct,
       round(100.0 * sum(n) FILTER (WHERE categoria IN ('Preta','Parda','Indígena'))
             / NULLIF(sum(n) FILTER (WHERE categoria <> 'Não declarada/sem informação'), 0), 2) AS ppi_pct_declarados,
       max(total) AS total_n,
       100.00 AS total_pct
FROM item1.freq_long
WHERE dimensao = 'Raça/cor'
GROUP BY etapa, ano;

CREATE VIEW item1.t13_ingressantes_raca AS
SELECT * FROM item1.v_raca_por_ano WHERE etapa = 'Ingressantes' ORDER BY ano;

CREATE VIEW item1.t14_concluintes_raca AS
SELECT * FROM item1.v_raca_por_ano WHERE etapa = 'Concluintes' ORDER BY ano;

-- ---------------------------------------------------------------------
-- 1.5 / 1.6 Gênero x raça/cor  —  ATENÇÃO: ESTIMATIVA
-- A base é agregada por curso e traz apenas os totais por gênero e por
-- raça/cor SEPARADAMENTE; não existe a contagem cruzada (ex.: mulheres
-- pretas). O cruzamento real só existe nos microdados de aluno (Sedap/INEP).
-- Aqui estimamos o cruzamento dentro de cada curso supondo independência
-- entre gênero e raça/cor NAQUELE curso:
--     n_est(g, r, curso) = n_g(curso) * n_r(curso) / n_total(curso)
-- e somamos os cursos. Como a composição varia entre cursos, a estimativa
-- é melhor que a independência global, mas continua sendo um modelo:
-- deve ser apresentada como "estimativa" no relatório.
-- ---------------------------------------------------------------------
CREATE TABLE item1.freq_genero_raca_estimada AS
WITH c AS (
    SELECT nu_ano_censo AS ano, v.etapa, v.total, v.fem, v.masc,
           v.bra, v.pre, v.par, v.ama, v.ind, v.nd
    FROM public.censo_pr_2012_2022 t
    CROSS JOIN LATERAL (VALUES
        ('Ingressantes', t.qt_ing,  t.qt_ing_fem,  t.qt_ing_masc,
         t.qt_ing_branca,  t.qt_ing_preta,  t.qt_ing_parda,  t.qt_ing_amarela,  t.qt_ing_indigena,  t.qt_ing_cornd),
        ('Concluintes',  t.qt_conc, t.qt_conc_fem, t.qt_conc_masc,
         t.qt_conc_branca, t.qt_conc_preta, t.qt_conc_parda, t.qt_conc_amarela, t.qt_conc_indigena, t.qt_conc_cornd)
    ) AS v(etapa, total, fem, masc, bra, pre, par, ama, ind, nd)
    WHERE v.total > 0
), e AS (
    SELECT c.ano, c.etapa, g.ordem_g, g.genero, r.ordem_r, r.raca,
           sum(g.n_g::numeric * r.n_r / c.total) AS n_est
    FROM c
    CROSS JOIN LATERAL (VALUES (1, 'Feminino', c.fem), (2, 'Masculino', c.masc)) AS g(ordem_g, genero, n_g)
    CROSS JOIN LATERAL (VALUES (1, 'Branca', c.bra), (2, 'Preta', c.pre), (3, 'Parda', c.par),
                               (4, 'Amarela', c.ama), (5, 'Indígena', c.ind), (6, 'Não declarada/sem informação', c.nd)) AS r(ordem_r, raca, n_r)
    GROUP BY c.ano, c.etapa, g.ordem_g, g.genero, r.ordem_r, r.raca
)
SELECT ano, etapa, ordem_g, genero, ordem_r, raca,
       round(n_est, 1) AS n_estimado,
       round(100.0 * n_est / sum(n_est) OVER (PARTITION BY ano, etapa), 2) AS pct_do_total,
       round(100.0 * n_est / sum(n_est) OVER (PARTITION BY ano, etapa, genero), 2) AS pct_dentro_genero,
       round(100.0 * n_est / sum(n_est) OVER (PARTITION BY ano, etapa, raca), 2) AS pct_dentro_raca
FROM e
ORDER BY etapa DESC, ano, ordem_g, ordem_r;

COMMENT ON TABLE item1.freq_genero_raca_estimada IS
  'ESTIMATIVA: cruzamento gênero x raça/cor supondo independência dentro de cada curso. A base não traz o cruzamento observado.';

-- Formato largo: uma linha por ano x gênero, colunas de raça/cor (n estimado e % dentro do gênero)
CREATE VIEW item1.v_genero_raca_estimada_larga AS
SELECT etapa, ano, genero,
       max(n_estimado)        FILTER (WHERE raca = 'Branca')        AS branca_n_est,
       max(pct_dentro_genero) FILTER (WHERE raca = 'Branca')        AS branca_pct,
       max(n_estimado)        FILTER (WHERE raca = 'Preta')         AS preta_n_est,
       max(pct_dentro_genero) FILTER (WHERE raca = 'Preta')         AS preta_pct,
       max(n_estimado)        FILTER (WHERE raca = 'Parda')         AS parda_n_est,
       max(pct_dentro_genero) FILTER (WHERE raca = 'Parda')         AS parda_pct,
       max(n_estimado)        FILTER (WHERE raca = 'Amarela')       AS amarela_n_est,
       max(pct_dentro_genero) FILTER (WHERE raca = 'Amarela')       AS amarela_pct,
       max(n_estimado)        FILTER (WHERE raca = 'Indígena')      AS indigena_n_est,
       max(pct_dentro_genero) FILTER (WHERE raca = 'Indígena')      AS indigena_pct,
       max(n_estimado)        FILTER (WHERE raca = 'Não declarada/sem informação') AS nao_declarada_n_est,
       max(pct_dentro_genero) FILTER (WHERE raca = 'Não declarada/sem informação') AS nao_declarada_pct,
       round(sum(n_estimado)) AS total_genero
FROM item1.freq_genero_raca_estimada
GROUP BY etapa, ano, ordem_g, genero;

CREATE VIEW item1.t15_ingressantes_genero_raca_est AS
SELECT ano, genero, branca_n_est, branca_pct, preta_n_est, preta_pct, parda_n_est, parda_pct,
       amarela_n_est, amarela_pct, indigena_n_est, indigena_pct,
       nao_declarada_n_est, nao_declarada_pct, total_genero
FROM item1.v_genero_raca_estimada_larga WHERE etapa = 'Ingressantes' ORDER BY ano, genero;

CREATE VIEW item1.t16_concluintes_genero_raca_est AS
SELECT ano, genero, branca_n_est, branca_pct, preta_n_est, preta_pct, parda_n_est, parda_pct,
       amarela_n_est, amarela_pct, indigena_n_est, indigena_pct,
       nao_declarada_n_est, nao_declarada_pct, total_genero
FROM item1.v_genero_raca_estimada_larga WHERE etapa = 'Concluintes' ORDER BY ano, genero;

-- ---------------------------------------------------------------------
-- 1.7 Síntese comparativa 2012 x 2022
--     var_n_pct = variação relativa da quantidade (%)
--     dif_pp    = diferença na participação, em pontos percentuais
-- ---------------------------------------------------------------------
CREATE VIEW item1.t17_sintese_2012_2022 AS
WITH base AS (
    SELECT etapa, dimensao, ordem, categoria, ano, n, pct, pct_declarados FROM item1.freq_long
    UNION ALL  -- grupo agregado PPI
    SELECT etapa, 'Raça/cor', 7, 'PPI (preta+parda+indígena)', ano, ppi_n, ppi_pct, ppi_pct_declarados
    FROM item1.v_raca_por_ano
    UNION ALL  -- total da etapa
    SELECT etapa, 'Total', 0, 'Total', ano, max(total), 100.00, NULL
    FROM item1.freq_long WHERE dimensao = 'Gênero'
    GROUP BY etapa, ano
)
SELECT etapa, dimensao, categoria,
       max(n)   FILTER (WHERE ano = 2012) AS n_2012,
       max(pct) FILTER (WHERE ano = 2012) AS pct_2012,
       max(n)   FILTER (WHERE ano = 2022) AS n_2022,
       max(pct) FILTER (WHERE ano = 2022) AS pct_2022,
       round(100.0 * (max(n) FILTER (WHERE ano = 2022) - max(n) FILTER (WHERE ano = 2012))
             / NULLIF(max(n) FILTER (WHERE ano = 2012), 0), 2) AS var_n_pct,
       max(pct) FILTER (WHERE ano = 2022) - max(pct) FILTER (WHERE ano = 2012) AS dif_pp,
       max(pct_declarados) FILTER (WHERE ano = 2012) AS pct_declarados_2012,
       max(pct_declarados) FILTER (WHERE ano = 2022) AS pct_declarados_2022
FROM base
GROUP BY etapa, dimensao, ordem, categoria
ORDER BY etapa DESC,
         CASE dimensao WHEN 'Total' THEN 0 WHEN 'Gênero' THEN 1 ELSE 2 END,
         ordem;

-- Síntese do cruzamento estimado (2012 x 2022), % do total da etapa
CREATE VIEW item1.t18_sintese_genero_raca_est_2012_2022 AS
SELECT etapa, genero, raca,
       max(n_estimado)   FILTER (WHERE ano = 2012) AS n_est_2012,
       max(pct_do_total) FILTER (WHERE ano = 2012) AS pct_2012,
       max(n_estimado)   FILTER (WHERE ano = 2022) AS n_est_2022,
       max(pct_do_total) FILTER (WHERE ano = 2022) AS pct_2022,
       max(pct_do_total) FILTER (WHERE ano = 2022) - max(pct_do_total) FILTER (WHERE ano = 2012) AS dif_pp
FROM item1.freq_genero_raca_estimada
GROUP BY etapa, ordem_g, genero, ordem_r, raca
ORDER BY etapa DESC, ordem_g, ordem_r;

-- ---------------------------------------------------------------------
-- Checagem de consistência (deve retornar 0 em todas as colunas)
-- ---------------------------------------------------------------------
SELECT count(*) FILTER (WHERE qt_ing  <> qt_ing_fem + qt_ing_masc) AS dif_ing_genero,
       count(*) FILTER (WHERE qt_ing  <> qt_ing_branca + qt_ing_preta + qt_ing_parda
                                        + qt_ing_amarela + qt_ing_indigena + qt_ing_cornd) AS dif_ing_raca,
       count(*) FILTER (WHERE qt_conc <> qt_conc_fem + qt_conc_masc) AS dif_conc_genero,
       count(*) FILTER (WHERE qt_conc <> qt_conc_branca + qt_conc_preta + qt_conc_parda
                                        + qt_conc_amarela + qt_conc_indigena + qt_conc_cornd) AS dif_conc_raca
FROM public.censo_pr_2012_2022;
