-- =====================================================================
-- 02b - ITEM 2: Preparação da base municipal para a análise espacial
-- Pré-requisito: 02a_ref_municipios_ibge.sql já executado.
-- Saídas no schema "item2" (lidas depois pelo R via DBI/RPostgres):
--   item2.validacao_chave       -> resultado das checagens da chave (item 2b)
--   item2.mun_ano               -> municípios COM oferta, por ano (agregado da base INEP)
--   item2.mun_painel            -> 399 municípios x 11 anos (zeros onde não há oferta)
--   item2.mun_2012_2022         -> 399 municípios, indicadores 2012 x 2022 (para mapas)
-- Chave: co_municipio (INEP) = co_municipio_ibge (IBGE), código de 7 dígitos.
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS item2;
CREATE EXTENSION IF NOT EXISTS unaccent;

-- ---------------------------------------------------------------------
-- 2b. Checagens da chave territorial ANTES da junção
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS item2.validacao_chave;
CREATE TABLE item2.validacao_chave AS
WITH inep AS (SELECT DISTINCT co_municipio, no_municipio FROM public.censo_pr_2012_2022),
     ibge AS (SELECT * FROM item2.ref_municipios_ibge)
SELECT * FROM (VALUES
  (1, 'Tipo da variável no INEP (co_municipio)',
      (SELECT data_type FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'censo_pr_2012_2022' AND column_name = 'co_municipio'),
      'numérico inteiro'),
  (2, 'Tipo da variável no IBGE (co_municipio_ibge)',
      (SELECT data_type FROM information_schema.columns
        WHERE table_schema = 'item2' AND table_name = 'ref_municipios_ibge' AND column_name = 'co_municipio_ibge'),
      'numérico inteiro'),
  (3, 'Nº de dígitos do código no INEP (mín-máx)',
      (SELECT min(length(co_municipio::text)) || '-' || max(length(co_municipio::text)) FROM public.censo_pr_2012_2022),
      '7-7'),
  (4, 'Nº de dígitos do código no IBGE (mín-máx)',
      (SELECT min(length(co_municipio_ibge::text)) || '-' || max(length(co_municipio_ibge::text)) FROM ibge),
      '7-7'),
  (5, 'Linhas do INEP com código de município ausente',
      (SELECT count(*)::text FROM public.censo_pr_2012_2022 WHERE co_municipio IS NULL), '0'),
  (6, 'Códigos do INEP que não começam com 41 (UF Paraná)',
      (SELECT count(DISTINCT co_municipio)::text FROM public.censo_pr_2012_2022 WHERE co_municipio::text NOT LIKE '41%'), '0'),
  (7, 'Códigos duplicados na referência IBGE',
      (SELECT (count(*) - count(DISTINCT co_municipio_ibge))::text FROM ibge), '0'),
  (8, 'Códigos INEP associados a mais de um nome de município',
      (SELECT count(*)::text FROM (SELECT co_municipio FROM inep GROUP BY 1 HAVING count(*) > 1) d), '0'),
  (9, 'Duplicidade curso x ano na base INEP (linhas - chaves distintas)',
      (SELECT (count(*) - count(DISTINCT (nu_ano_censo, co_curso)))::text FROM public.censo_pr_2012_2022), '0'),
  (10, 'Municípios distintos com oferta na base INEP',
      (SELECT count(DISTINCT co_municipio)::text FROM public.censo_pr_2012_2022), 'informativo'),
  (11, 'Códigos INEP sem correspondência no IBGE',
      (SELECT count(*)::text FROM (SELECT DISTINCT co_municipio FROM inep) i
        WHERE NOT EXISTS (SELECT 1 FROM ibge b WHERE b.co_municipio_ibge = i.co_municipio)), '0'),
  (12, 'Códigos com correspondência mas nome diferente (sem acento/caixa)',
      (SELECT count(*)::text FROM inep i JOIN ibge b ON b.co_municipio_ibge = i.co_municipio
        WHERE lower(unaccent(trim(i.no_municipio))) <> lower(unaccent(trim(b.no_municipio_ibge)))), '0'),
  (13, 'Municípios IBGE sem oferta na base INEP (recebem zero)',
      (SELECT count(*)::text FROM ibge b
        WHERE NOT EXISTS (SELECT 1 FROM inep i WHERE i.co_municipio = b.co_municipio_ibge)), 'informativo')
) AS v(ordem, checagem, resultado, esperado);

-- Detalhe: lista de divergências de nome (se houver) para conferência manual
DROP VIEW IF EXISTS item2.v_divergencia_nomes;
CREATE VIEW item2.v_divergencia_nomes AS
SELECT DISTINCT i.co_municipio, i.no_municipio AS nome_inep, b.no_municipio_ibge AS nome_ibge
FROM public.censo_pr_2012_2022 i
JOIN item2.ref_municipios_ibge b ON b.co_municipio_ibge = i.co_municipio
WHERE lower(unaccent(trim(i.no_municipio))) <> lower(unaccent(trim(b.no_municipio_ibge)));

-- ---------------------------------------------------------------------
-- Agregado município x ano (apenas municípios com oferta de curso)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS item2.mun_ano CASCADE;
CREATE TABLE item2.mun_ano AS
SELECT co_municipio::integer          AS co_municipio,
       nu_ano_censo::integer          AS ano,
       sum(qt_curso)::integer         AS n_cursos,   -- QT_CURSO (dicionário); ABI = 0, não conta como curso
       count(DISTINCT co_ies)::integer AS n_ies,
       -- ingressantes
       sum(qt_ing)::integer           AS ing_total,
       sum(qt_ing_fem)::integer       AS ing_fem,
       sum(qt_ing_masc)::integer      AS ing_masc,
       sum(qt_ing_branca)::integer    AS ing_branca,
       sum(qt_ing_preta)::integer     AS ing_preta,
       sum(qt_ing_parda)::integer     AS ing_parda,
       sum(qt_ing_amarela)::integer   AS ing_amarela,
       sum(qt_ing_indigena)::integer  AS ing_indigena,
       sum(qt_ing_cornd)::integer     AS ing_cor_nd,
       -- concluintes
       sum(qt_conc)::integer          AS conc_total,
       sum(qt_conc_fem)::integer      AS conc_fem,
       sum(qt_conc_masc)::integer     AS conc_masc,
       sum(qt_conc_branca)::integer   AS conc_branca,
       sum(qt_conc_preta)::integer    AS conc_preta,
       sum(qt_conc_parda)::integer    AS conc_parda,
       sum(qt_conc_amarela)::integer  AS conc_amarela,
       sum(qt_conc_indigena)::integer AS conc_indigena,
       sum(qt_conc_cornd)::integer    AS conc_cor_nd
FROM public.censo_pr_2012_2022
GROUP BY co_municipio, nu_ano_censo;
ALTER TABLE item2.mun_ano ADD PRIMARY KEY (co_municipio, ano);

-- ---------------------------------------------------------------------
-- Painel completo: 399 municípios x 11 anos (= 4.389 linhas)
-- Municípios/anos sem oferta recebem 0 nas contagens e NULL nos percentuais.
-- Percentuais:
--   *_pct_fem       = % feminino
--   *_pct_ppi       = % pretos+pardos+indígenas sobre o total
--   *_pct_ppi_decl  = % PPI só entre quem declarou raça/cor
--   *_pct_cor_nd    = % sem declaração de raça/cor (qualidade do dado)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS item2.mun_painel CASCADE;
CREATE TABLE item2.mun_painel AS
WITH anos AS (SELECT generate_series(2012, 2022) AS ano),
p AS (
    SELECT r.co_municipio_ibge AS co_municipio,
           lpad(r.co_municipio_ibge::text, 7, '0') AS co_municipio_txt,
           r.no_municipio_ibge AS no_municipio,
           r.no_mesorregiao, r.no_microrregiao, r.no_regiao_intermediaria, r.no_regiao_imediata,
           a.ano,
           (m.co_municipio IS NOT NULL) AS tem_oferta,
           coalesce(m.n_cursos, 0)      AS n_cursos,       coalesce(m.n_ies, 0)          AS n_ies,
           coalesce(m.ing_total, 0)     AS ing_total,      coalesce(m.ing_fem, 0)        AS ing_fem,
           coalesce(m.ing_masc, 0)      AS ing_masc,       coalesce(m.ing_branca, 0)     AS ing_branca,
           coalesce(m.ing_preta, 0)     AS ing_preta,      coalesce(m.ing_parda, 0)      AS ing_parda,
           coalesce(m.ing_amarela, 0)   AS ing_amarela,    coalesce(m.ing_indigena, 0)   AS ing_indigena,
           coalesce(m.ing_cor_nd, 0)    AS ing_cor_nd,
           coalesce(m.conc_total, 0)    AS conc_total,     coalesce(m.conc_fem, 0)       AS conc_fem,
           coalesce(m.conc_masc, 0)     AS conc_masc,      coalesce(m.conc_branca, 0)    AS conc_branca,
           coalesce(m.conc_preta, 0)    AS conc_preta,     coalesce(m.conc_parda, 0)     AS conc_parda,
           coalesce(m.conc_amarela, 0)  AS conc_amarela,   coalesce(m.conc_indigena, 0)  AS conc_indigena,
           coalesce(m.conc_cor_nd, 0)   AS conc_cor_nd
    FROM item2.ref_municipios_ibge r
    CROSS JOIN anos a
    LEFT JOIN item2.mun_ano m ON m.co_municipio = r.co_municipio_ibge AND m.ano = a.ano
)
SELECT p.*,
       round(100.0 * ing_fem / NULLIF(ing_total, 0), 2)                                       AS ing_pct_fem,
       round(100.0 * (ing_preta + ing_parda + ing_indigena) / NULLIF(ing_total, 0), 2)         AS ing_pct_ppi,
       round(100.0 * (ing_preta + ing_parda + ing_indigena) / NULLIF(ing_total - ing_cor_nd, 0), 2) AS ing_pct_ppi_decl,
       round(100.0 * ing_cor_nd / NULLIF(ing_total, 0), 2)                                     AS ing_pct_cor_nd,
       round(100.0 * conc_fem / NULLIF(conc_total, 0), 2)                                      AS conc_pct_fem,
       round(100.0 * (conc_preta + conc_parda + conc_indigena) / NULLIF(conc_total, 0), 2)     AS conc_pct_ppi,
       round(100.0 * (conc_preta + conc_parda + conc_indigena) / NULLIF(conc_total - conc_cor_nd, 0), 2) AS conc_pct_ppi_decl,
       round(100.0 * conc_cor_nd / NULLIF(conc_total, 0), 2)                                   AS conc_pct_cor_nd
FROM p;
ALTER TABLE item2.mun_painel ADD PRIMARY KEY (co_municipio, ano);

-- ---------------------------------------------------------------------
-- Base larga 2012 x 2022: uma linha por município (399), pronta para mapas/GeoDa
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS item2.mun_2012_2022;
CREATE TABLE item2.mun_2012_2022 AS
SELECT co_municipio, co_municipio_txt, no_municipio, no_mesorregiao, no_regiao_intermediaria,
       bool_or(tem_oferta) FILTER (WHERE ano = 2012) AS tem_oferta_2012,
       bool_or(tem_oferta) FILTER (WHERE ano = 2022) AS tem_oferta_2022,
       max(ing_total)        FILTER (WHERE ano = 2012) AS ing_total_2012,
       max(ing_total)        FILTER (WHERE ano = 2022) AS ing_total_2022,
       max(ing_pct_fem)      FILTER (WHERE ano = 2012) AS ing_pct_fem_2012,
       max(ing_pct_fem)      FILTER (WHERE ano = 2022) AS ing_pct_fem_2022,
       max(ing_pct_ppi)      FILTER (WHERE ano = 2012) AS ing_pct_ppi_2012,
       max(ing_pct_ppi)      FILTER (WHERE ano = 2022) AS ing_pct_ppi_2022,
       max(ing_pct_ppi_decl) FILTER (WHERE ano = 2012) AS ing_pct_ppi_decl_2012,
       max(ing_pct_ppi_decl) FILTER (WHERE ano = 2022) AS ing_pct_ppi_decl_2022,
       max(ing_pct_cor_nd)   FILTER (WHERE ano = 2012) AS ing_pct_cor_nd_2012,
       max(ing_pct_cor_nd)   FILTER (WHERE ano = 2022) AS ing_pct_cor_nd_2022,
       max(conc_total)       FILTER (WHERE ano = 2012) AS conc_total_2012,
       max(conc_total)       FILTER (WHERE ano = 2022) AS conc_total_2022,
       max(conc_pct_fem)     FILTER (WHERE ano = 2012) AS conc_pct_fem_2012,
       max(conc_pct_fem)     FILTER (WHERE ano = 2022) AS conc_pct_fem_2022,
       max(conc_pct_ppi)     FILTER (WHERE ano = 2012) AS conc_pct_ppi_2012,
       max(conc_pct_ppi)     FILTER (WHERE ano = 2022) AS conc_pct_ppi_2022,
       max(conc_pct_ppi_decl) FILTER (WHERE ano = 2012) AS conc_pct_ppi_decl_2012,
       max(conc_pct_ppi_decl) FILTER (WHERE ano = 2022) AS conc_pct_ppi_decl_2022,
       max(conc_pct_cor_nd)  FILTER (WHERE ano = 2012) AS conc_pct_cor_nd_2012,
       max(conc_pct_cor_nd)  FILTER (WHERE ano = 2022) AS conc_pct_cor_nd_2022,
       -- totais do período 2012-2022 (somatório dos 11 anos)
       sum(ing_total)  AS ing_total_periodo,
       sum(conc_total) AS conc_total_periodo,
       round(100.0 * sum(ing_fem) / NULLIF(sum(ing_total), 0), 2) AS ing_pct_fem_periodo,
       round(100.0 * sum(ing_preta + ing_parda + ing_indigena) / NULLIF(sum(ing_total), 0), 2) AS ing_pct_ppi_periodo
FROM item2.mun_painel
GROUP BY co_municipio, co_municipio_txt, no_municipio, no_mesorregiao, no_regiao_intermediaria;
ALTER TABLE item2.mun_2012_2022 ADD PRIMARY KEY (co_municipio);

-- ---------------------------------------------------------------------
-- 2c (lado SQL). Validação: totais preservados e 399 municípios
-- ---------------------------------------------------------------------
SELECT 'municipios no painel' AS checagem, count(DISTINCT co_municipio)::text AS resultado, '399' AS esperado FROM item2.mun_painel
UNION ALL SELECT 'linhas no painel', count(*)::text, '4389' FROM item2.mun_painel
UNION ALL SELECT 'linhas na base larga', count(*)::text, '399' FROM item2.mun_2012_2022
UNION ALL SELECT 'ingressantes: base original - painel',
       ((SELECT sum(qt_ing) FROM public.censo_pr_2012_2022) - (SELECT sum(ing_total) FROM item2.mun_painel))::text, '0'
UNION ALL SELECT 'concluintes: base original - painel',
       ((SELECT sum(qt_conc) FROM public.censo_pr_2012_2022) - (SELECT sum(conc_total) FROM item2.mun_painel))::text, '0';
