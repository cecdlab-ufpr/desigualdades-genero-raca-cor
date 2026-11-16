-- =====================================================================
-- 03 - Análises complementares para o relatório parcial
-- (eixos 1, 2, 5, 6, 7-10, 11 e 12 do "Roteiro para o relatório")
-- Pré-requisitos: 00, 00b, 01, 02a e 02b executados.
-- Saídas no schema "relatorio".
-- Convenções:
--   pct_ppi_decl = (pretos + pardos + indígenas) / (total - sem declaração/informação)
--   var_pct      = NULL quando o valor inicial é 0 (variação % não definida)
-- =====================================================================
DROP SCHEMA IF EXISTS relatorio CASCADE;
CREATE SCHEMA relatorio;

-- ---------------------------------------------------------------------
-- Eixo 1. Caracterização da base por ano
-- ---------------------------------------------------------------------
CREATE TABLE relatorio.r01_caracterizacao_ano AS
SELECT nu_ano_censo AS ano,
       count(*)                          AS registros,
       sum(qt_curso)                     AS cursos,
       count(*) FILTER (WHERE qt_curso = 0) AS registros_abi,
       count(DISTINCT co_ies)            AS ies,
       count(DISTINCT co_municipio)      AS municipios_com_oferta,
       sum(qt_vg_total)                  AS vagas,
       sum(qt_inscrito_total)            AS inscritos,
       sum(qt_ing)                       AS ingressantes,
       sum(qt_mat)                       AS matriculas,
       sum(qt_conc)                      AS concluintes
FROM public.censo_pr_2012_2022
GROUP BY nu_ano_censo
ORDER BY ano;

-- ---------------------------------------------------------------------
-- Eixo 2. Qualidade: completude das variáveis analisadas e sem declaração por ano
-- ---------------------------------------------------------------------
CREATE TABLE relatorio.r02a_completude AS
SELECT v.variavel,
       count(*)                                   AS registros,
       count(*) FILTER (WHERE v.valor IS NULL)    AS ausentes,
       round(100.0 * count(*) FILTER (WHERE v.valor IS NULL) / count(*), 2) AS pct_ausentes,
       count(*) FILTER (WHERE v.valor < 0)        AS negativos
FROM public.censo_pr_2012_2022 t
CROSS JOIN LATERAL (VALUES
  ('co_municipio', t.co_municipio::numeric), ('qt_ing', t.qt_ing), ('qt_ing_fem', t.qt_ing_fem),
  ('qt_ing_masc', t.qt_ing_masc), ('qt_ing_branca', t.qt_ing_branca), ('qt_ing_preta', t.qt_ing_preta),
  ('qt_ing_parda', t.qt_ing_parda), ('qt_ing_amarela', t.qt_ing_amarela), ('qt_ing_indigena', t.qt_ing_indigena),
  ('qt_ing_cornd', t.qt_ing_cornd), ('qt_conc', t.qt_conc), ('qt_conc_fem', t.qt_conc_fem),
  ('qt_conc_masc', t.qt_conc_masc), ('qt_conc_branca', t.qt_conc_branca), ('qt_conc_preta', t.qt_conc_preta),
  ('qt_conc_parda', t.qt_conc_parda), ('qt_conc_amarela', t.qt_conc_amarela), ('qt_conc_indigena', t.qt_conc_indigena),
  ('qt_conc_cornd', t.qt_conc_cornd), ('tp_rede', t.tp_rede), ('co_cine_area_geral', t.co_cine_area_geral::numeric)
) AS v(variavel, valor)
GROUP BY v.variavel;

-- Valores discrepantes: cursos com ingressantes acima de Q3 + 3*IQR do ano (cerca externa de Tukey)
CREATE TABLE relatorio.r02b_discrepantes_curso AS
WITH q AS (
    SELECT nu_ano_censo AS ano,
           percentile_cont(0.25) WITHIN GROUP (ORDER BY qt_ing) AS q1,
           percentile_cont(0.75) WITHIN GROUP (ORDER BY qt_ing) AS q3
    FROM public.censo_pr_2012_2022 WHERE qt_curso = 1 GROUP BY 1
)
SELECT t.nu_ano_censo AS ano, t.no_municipio, t.co_ies, t.no_curso, t.qt_ing,
       round((q.q3 + 3 * (q.q3 - q.q1))::numeric, 1) AS limite_superior
FROM public.censo_pr_2012_2022 t
JOIN q ON q.ano = t.nu_ano_censo
WHERE t.qt_curso = 1 AND t.qt_ing > q.q3 + 3 * (q.q3 - q.q1)
ORDER BY ano, qt_ing DESC;

CREATE VIEW relatorio.r02c_discrepantes_resumo AS
SELECT ano, count(*) AS cursos_discrepantes, min(limite_superior) AS limite_superior,
       max(qt_ing) AS maior_valor, sum(qt_ing) AS ingressantes_nesses_cursos
FROM relatorio.r02b_discrepantes_curso GROUP BY ano ORDER BY ano;

-- ---------------------------------------------------------------------
-- Eixo 5. Medidas-resumo
-- (a) Ingressantes por curso (distribuição entre cursos, ABI excluídos)
-- (b) Indicadores municipais (municípios com oferta no ano; denominador > 0)
-- ---------------------------------------------------------------------
CREATE TABLE relatorio.r05a_medidas_curso AS
SELECT nu_ano_censo AS ano, 'Ingressantes por curso'::text AS indicador,
       count(*) AS n,
       round(avg(qt_ing), 2) AS media,
       percentile_disc(0.5) WITHIN GROUP (ORDER BY qt_ing) AS mediana,
       mode() WITHIN GROUP (ORDER BY qt_ing) AS moda,
       min(qt_ing) AS minimo,
       percentile_cont(0.10) WITHIN GROUP (ORDER BY qt_ing) AS p10,
       percentile_cont(0.25) WITHIN GROUP (ORDER BY qt_ing) AS q1,
       percentile_cont(0.75) WITHIN GROUP (ORDER BY qt_ing) AS q3,
       percentile_cont(0.90) WITHIN GROUP (ORDER BY qt_ing) AS p90,
       max(qt_ing) AS maximo,
       max(qt_ing) - min(qt_ing) AS amplitude,
       round(var_samp(qt_ing), 2) AS variancia,
       round(stddev_samp(qt_ing), 2) AS desvio_padrao,
       round(100 * stddev_samp(qt_ing) / NULLIF(avg(qt_ing), 0), 1) AS cv_pct
FROM public.censo_pr_2012_2022
WHERE qt_curso = 1
GROUP BY nu_ano_censo
ORDER BY ano;

CREATE TABLE relatorio.r05b_medidas_municipio AS
WITH v AS (
    SELECT p.ano, x.indicador, x.ordem, x.valor
    FROM item2.mun_painel p
    CROSS JOIN LATERAL (VALUES
        (1, 'Ingressantes (n)',                     p.ing_total::numeric,  p.ing_total),
        (2, 'Ingressantes: % feminino',             p.ing_pct_fem,         p.ing_total),
        (3, 'Ingressantes: % PPI (declarados)',     p.ing_pct_ppi_decl,    p.ing_total - p.ing_cor_nd),
        (4, 'Ingressantes: % sem declaração cor',   p.ing_pct_cor_nd,      p.ing_total),
        (5, 'Concluintes (n)',                      p.conc_total::numeric, p.conc_total),
        (6, 'Concluintes: % feminino',              p.conc_pct_fem,        p.conc_total),
        (7, 'Concluintes: % PPI (declarados)',      p.conc_pct_ppi_decl,   p.conc_total - p.conc_cor_nd)
    ) AS x(ordem, indicador, valor, denominador)
    WHERE x.denominador > 0
)
SELECT ano, ordem, indicador, count(*) AS municipios,
       round(avg(valor), 2) AS media,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY valor)::numeric, 2) AS mediana,
       round(min(valor), 2) AS minimo,
       round(percentile_cont(0.10) WITHIN GROUP (ORDER BY valor)::numeric, 2) AS p10,
       round(percentile_cont(0.25) WITHIN GROUP (ORDER BY valor)::numeric, 2) AS q1,
       round(percentile_cont(0.75) WITHIN GROUP (ORDER BY valor)::numeric, 2) AS q3,
       round(percentile_cont(0.90) WITHIN GROUP (ORDER BY valor)::numeric, 2) AS p90,
       round(max(valor), 2) AS maximo,
       round(max(valor) - min(valor), 2) AS amplitude,
       round(var_samp(valor), 2) AS variancia,
       round(stddev_samp(valor), 2) AS desvio_padrao,
       round(100 * stddev_samp(valor) / NULLIF(avg(valor), 0), 1) AS cv_pct
FROM v
GROUP BY ano, ordem, indicador
ORDER BY ordem, ano;

-- ---------------------------------------------------------------------
-- Eixo 6. Comparação entre grupos
-- Função auxiliar de agregação: uma linha por (grupo, ano)
-- ---------------------------------------------------------------------
CREATE VIEW relatorio.v_base_grupos AS
SELECT t.nu_ano_censo AS ano,
       CASE t.tp_rede WHEN 1 THEN 'Pública' WHEN 2 THEN 'Privada' END AS rede,
       t.no_cine_area_geral AS area_geral,
       r.no_mesorregiao AS mesorregiao,
       t.qt_ing, t.qt_ing_fem, t.qt_ing_cornd,
       t.qt_ing_preta + t.qt_ing_parda + t.qt_ing_indigena AS qt_ing_ppi,
       t.qt_conc, t.qt_conc_fem, t.qt_conc_cornd,
       t.qt_conc_preta + t.qt_conc_parda + t.qt_conc_indigena AS qt_conc_ppi
FROM public.censo_pr_2012_2022 t
JOIN item2.ref_municipios_ibge r ON r.co_municipio_ibge = t.co_municipio;

-- 6a. Rede pública x privada
CREATE TABLE relatorio.r06a_rede AS
SELECT ano, rede,
       sum(qt_ing) AS ing, round(100.0 * sum(qt_ing) / sum(sum(qt_ing)) OVER (PARTITION BY ano), 2) AS pct_ing_do_ano,
       round(100.0 * sum(qt_ing_fem) / NULLIF(sum(qt_ing), 0), 2) AS ing_pct_fem,
       round(100.0 * sum(qt_ing_ppi) / NULLIF(sum(qt_ing) - sum(qt_ing_cornd), 0), 2) AS ing_pct_ppi_decl,
       round(100.0 * sum(qt_ing_cornd) / NULLIF(sum(qt_ing), 0), 2) AS ing_pct_cor_nd,
       sum(qt_conc) AS conc,
       round(100.0 * sum(qt_conc_fem) / NULLIF(sum(qt_conc), 0), 2) AS conc_pct_fem,
       round(100.0 * sum(qt_conc_ppi) / NULLIF(sum(qt_conc) - sum(qt_conc_cornd), 0), 2) AS conc_pct_ppi_decl,
       round(100.0 * sum(qt_conc_cornd) / NULLIF(sum(qt_conc), 0), 2) AS conc_pct_cor_nd
FROM relatorio.v_base_grupos
GROUP BY ano, rede
ORDER BY ano, rede DESC;

-- 6b. Área geral do conhecimento (CINE), 2012 x 2022
CREATE TABLE relatorio.r06b_area AS
WITH a AS (
    SELECT area_geral, ano, sum(qt_ing) ing, sum(qt_ing_fem) fem, sum(qt_ing_ppi) ppi, sum(qt_ing_cornd) nd
    FROM relatorio.v_base_grupos WHERE ano IN (2012, 2022) GROUP BY 1, 2
)
SELECT area_geral,
       max(ing) FILTER (WHERE ano = 2012) AS ing_2012,
       max(ing) FILTER (WHERE ano = 2022) AS ing_2022,
       max(ing) FILTER (WHERE ano = 2022) - max(ing) FILTER (WHERE ano = 2012) AS var_abs,
       round(100.0 * (max(ing) FILTER (WHERE ano = 2022) - max(ing) FILTER (WHERE ano = 2012))
             / NULLIF(max(ing) FILTER (WHERE ano = 2012), 0), 1) AS var_pct,
       round(100.0 * max(fem) FILTER (WHERE ano = 2012) / NULLIF(max(ing) FILTER (WHERE ano = 2012), 0), 1) AS pct_fem_2012,
       round(100.0 * max(fem) FILTER (WHERE ano = 2022) / NULLIF(max(ing) FILTER (WHERE ano = 2022), 0), 1) AS pct_fem_2022,
       round(100.0 * max(ppi) FILTER (WHERE ano = 2012) / NULLIF(max(ing - nd) FILTER (WHERE ano = 2012), 0), 1) AS pct_ppi_decl_2012,
       round(100.0 * max(ppi) FILTER (WHERE ano = 2022) / NULLIF(max(ing - nd) FILTER (WHERE ano = 2022), 0), 1) AS pct_ppi_decl_2022
FROM a GROUP BY area_geral
ORDER BY ing_2022 DESC NULLS LAST;

-- 6c. Mesorregião geográfica (IBGE), 2012 x 2022
CREATE TABLE relatorio.r06c_mesorregiao AS
WITH m AS (
    SELECT mesorregiao, ano, sum(qt_ing) ing, sum(qt_ing_fem) fem, sum(qt_ing_ppi) ppi, sum(qt_ing_cornd) nd,
           sum(qt_conc) conc
    FROM relatorio.v_base_grupos WHERE ano IN (2012, 2022) GROUP BY 1, 2
)
SELECT mesorregiao,
       max(ing) FILTER (WHERE ano = 2012) AS ing_2012,
       max(ing) FILTER (WHERE ano = 2022) AS ing_2022,
       round(100.0 * (max(ing) FILTER (WHERE ano = 2022) - max(ing) FILTER (WHERE ano = 2012))
             / NULLIF(max(ing) FILTER (WHERE ano = 2012), 0), 1) AS var_pct,
       round(100.0 * max(fem) FILTER (WHERE ano = 2022) / NULLIF(max(ing) FILTER (WHERE ano = 2022), 0), 1) AS pct_fem_2022,
       round(100.0 * max(ppi) FILTER (WHERE ano = 2012) / NULLIF(max(ing - nd) FILTER (WHERE ano = 2012), 0), 1) AS pct_ppi_decl_2012,
       round(100.0 * max(ppi) FILTER (WHERE ano = 2022) / NULLIF(max(ing - nd) FILTER (WHERE ano = 2022), 0), 1) AS pct_ppi_decl_2022,
       round(100.0 * max(nd)  FILTER (WHERE ano = 2012) / NULLIF(max(ing) FILTER (WHERE ano = 2012), 0), 1) AS pct_cor_nd_2012,
       round(100.0 * max(nd)  FILTER (WHERE ano = 2022) / NULLIF(max(ing) FILTER (WHERE ano = 2022), 0), 1) AS pct_cor_nd_2022
FROM m GROUP BY mesorregiao
ORDER BY ing_2022 DESC NULLS LAST;

-- ---------------------------------------------------------------------
-- Eixo 11. Série temporal anual com variações (eixos 7, 8, 9 e 10)
-- ---------------------------------------------------------------------
CREATE TABLE relatorio.r11_serie_temporal AS
WITH s AS (
    SELECT ano, etapa,
           max(total) AS total,
           max(pct) FILTER (WHERE categoria = 'Feminino') AS pct_fem,
           max(pct) FILTER (WHERE categoria = 'Não declarada/sem informação') AS pct_cor_nd,
           round(100.0 * sum(n) FILTER (WHERE categoria IN ('Preta','Parda','Indígena'))
                 / NULLIF(sum(n) FILTER (WHERE dimensao = 'Raça/cor' AND categoria <> 'Não declarada/sem informação'), 0), 2) AS pct_ppi_decl
    FROM item1.freq_long GROUP BY ano, etapa
)
SELECT etapa, ano, total,
       total - lag(total) OVER w AS var_abs_ano_anterior,
       round(100.0 * (total - lag(total) OVER w) / NULLIF(lag(total) OVER w, 0), 2) AS var_pct_ano_anterior,
       round(100.0 * total / first_value(total) OVER w, 1) AS indice_2012_100,
       pct_fem,  round(pct_fem  - lag(pct_fem)  OVER w, 2) AS dif_pp_fem,
       pct_ppi_decl, round(pct_ppi_decl - lag(pct_ppi_decl) OVER w, 2) AS dif_pp_ppi_decl,
       pct_cor_nd
FROM s
WINDOW w AS (PARTITION BY etapa ORDER BY ano)
ORDER BY etapa DESC, ano;

-- Tendência linear (MQO) dos indicadores ao longo de 2012-2022 e taxa média anual
CREATE TABLE relatorio.r11b_tendencia AS
SELECT etapa,
       round(regr_slope(total, ano)::numeric, 1)        AS tendencia_total_por_ano,
       round(regr_r2(total, ano)::numeric, 3)           AS r2_total,
       round(regr_slope(pct_fem, ano)::numeric, 3)      AS tendencia_pp_fem_por_ano,
       round(regr_r2(pct_fem, ano)::numeric, 3)         AS r2_fem,
       round(regr_slope(pct_ppi_decl, ano)::numeric, 3) AS tendencia_pp_ppi_decl_por_ano,
       round(regr_r2(pct_ppi_decl, ano)::numeric, 3)    AS r2_ppi_decl,
       round(100 * (power(max(total) FILTER (WHERE ano = 2022)::numeric / max(total) FILTER (WHERE ano = 2012), 1.0 / 10) - 1), 2)
                                                        AS taxa_media_anual_pct
FROM relatorio.r11_serie_temporal
GROUP BY etapa;

-- ---------------------------------------------------------------------
-- Eixo 12. Análise por unidade de observação (município)
-- ---------------------------------------------------------------------
-- 12a. Concentração: participação do maior município, dos 5 maiores e índice HHI
CREATE TABLE relatorio.r12a_concentracao AS
WITH r AS (
    SELECT ano, co_municipio, no_municipio, ing_total,
           100.0 * ing_total / sum(ing_total) OVER (PARTITION BY ano) AS share,
           row_number() OVER (PARTITION BY ano ORDER BY ing_total DESC) AS pos
    FROM item2.mun_painel
)
SELECT ano,
       count(*) FILTER (WHERE ing_total > 0)           AS municipios_com_ingressantes,
       count(*) FILTER (WHERE ing_total = 0)           AS municipios_sem_ingressantes,
       max(no_municipio) FILTER (WHERE pos = 1)        AS maior_municipio,
       round(sum(share) FILTER (WHERE pos = 1), 2)     AS pct_maior,
       round(sum(share) FILTER (WHERE pos <= 5), 2)    AS pct_5_maiores,
       round(sum(share) FILTER (WHERE pos <= 10), 2)   AS pct_10_maiores,
       round(sum(power(share, 2))::numeric, 0)         AS hhi   -- 0 a 10.000
FROM r GROUP BY ano ORDER BY ano;

-- 12b. Variação municipal 2012 x 2022 (municípios com oferta em pelo menos um dos anos)
CREATE TABLE relatorio.r12b_variacao_municipal AS
SELECT co_municipio, no_municipio, no_mesorregiao,
       ing_total_2012, ing_total_2022,
       ing_total_2022 - ing_total_2012 AS var_abs,
       CASE WHEN ing_total_2012 > 0
            THEN round(100.0 * (ing_total_2022 - ing_total_2012) / ing_total_2012, 1) END AS var_pct,
       CASE WHEN ing_total_2012 = 0 AND ing_total_2022 > 0 THEN 'Passou a ter ingressantes'
            WHEN ing_total_2012 > 0 AND ing_total_2022 = 0 THEN 'Deixou de ter ingressantes'
            WHEN ing_total_2022 > ing_total_2012 THEN 'Cresceu'
            WHEN ing_total_2022 < ing_total_2012 THEN 'Reduziu'
            ELSE 'Estável' END AS situacao,
       ing_pct_fem_2012, ing_pct_fem_2022,
       ing_pct_fem_2022 - ing_pct_fem_2012 AS dif_pp_fem,
       ing_pct_ppi_decl_2012, ing_pct_ppi_decl_2022,
       ing_pct_ppi_decl_2022 - ing_pct_ppi_decl_2012 AS dif_pp_ppi_decl
FROM item2.mun_2012_2022
WHERE ing_total_2012 > 0 OR ing_total_2022 > 0
ORDER BY ing_total_2022 DESC;

CREATE VIEW relatorio.r12c_situacao_municipal AS
SELECT situacao, count(*) AS municipios, sum(ing_total_2012) AS ing_2012, sum(ing_total_2022) AS ing_2022
FROM relatorio.r12b_variacao_municipal GROUP BY situacao ORDER BY municipios DESC;

-- 12d. Ranking dos 10 maiores municípios em 2022 (pequenas frequências: % só para n >= 100)
CREATE VIEW relatorio.r12d_top10_2022 AS
SELECT row_number() OVER (ORDER BY ing_total_2022 DESC) AS posicao, no_municipio, no_mesorregiao,
       ing_total_2012, ing_total_2022, var_pct, ing_pct_fem_2022, ing_pct_ppi_decl_2022, dif_pp_ppi_decl
FROM relatorio.r12b_variacao_municipal
ORDER BY ing_total_2022 DESC
LIMIT 10;

-- 12e. Extremos de % PPI e % feminino entre municípios com pelo menos 100 ingressantes em 2022
CREATE VIEW relatorio.r12e_extremos_2022 AS
(SELECT 'Maior % PPI (declarados)' AS criterio, no_municipio, ing_total_2022, ing_pct_ppi_decl_2022 AS valor
   FROM relatorio.r12b_variacao_municipal WHERE ing_total_2022 >= 100 ORDER BY ing_pct_ppi_decl_2022 DESC LIMIT 5)
UNION ALL
(SELECT 'Menor % PPI (declarados)', no_municipio, ing_total_2022, ing_pct_ppi_decl_2022
   FROM relatorio.r12b_variacao_municipal WHERE ing_total_2022 >= 100 ORDER BY ing_pct_ppi_decl_2022 ASC LIMIT 5)
UNION ALL
(SELECT 'Maior % feminino', no_municipio, ing_total_2022, ing_pct_fem_2022
   FROM relatorio.r12b_variacao_municipal WHERE ing_total_2022 >= 100 ORDER BY ing_pct_fem_2022 DESC LIMIT 5)
UNION ALL
(SELECT 'Menor % feminino', no_municipio, ing_total_2022, ing_pct_fem_2022
   FROM relatorio.r12b_variacao_municipal WHERE ing_total_2022 >= 100 ORDER BY ing_pct_fem_2022 ASC LIMIT 5);
