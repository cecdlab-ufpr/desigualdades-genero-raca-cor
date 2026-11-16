-- =====================================================================
-- 04b - ETAPA 2: painéis para os métodos estatísticos (schema "etapa2")
-- Pré-requisitos: 00b (ajustes), 02a (ref_municipios_ibge) e 04a (censo 2022).
-- Foco do trabalho: GÊNERO e RAÇA/COR (não apenas indígenas).
-- Dois desfechos principais, cada um com seu denominador:
--   FEM = mulheres      / total de estudantes            (denominador: *_tot)
--   PPI = pretos+pardos+indígenas / total - sem declaração (denominador: *_decl)
-- O denominador de PPI exclui "não declarada/sem informação" porque o peso
-- dessa categoria varia de ~62% (2012) a ~8-22% (2022) entre os ingressantes.
-- Saídas:
--   etapa2.painel_curso     curso x ano, formato longo (base do GLMM)
--   etapa2.validacao_painel checagens de consistência
--   etapa2.serie_{ano,area,mesorregiao,rede}  séries anuais (taxas por 1.000)
--   etapa2.painel_mun_ano   município x ano (desigualdade, Moran/LISA)
-- Todos os objetos são recriados, podendo reexecutar o script.
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS etapa2;

-- ---------------------------------------------------------------------
-- 1. Painel longo: uma linha por curso x ano
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS etapa2.painel_curso CASCADE;
CREATE TABLE etapa2.painel_curso AS
SELECT t.nu_ano_censo::integer                     AS ano,
       t.co_curso::bigint                          AS cod_curso,
       t.co_ies::bigint                            AS cod_ies,
       t.co_municipio::integer                     AS cod_municipio,
       r.no_municipio_ibge                         AS municipio,
       r.no_mesorregiao                            AS mesorregiao,
       t.no_cine_area_geral                        AS area,
       CASE t.tp_rede WHEN 1 THEN 'Pública' WHEN 2 THEN 'Privada' END AS rede,
       -- ingressantes
       t.qt_ing::integer                           AS ing_tot,
       t.qt_ing_fem::integer                       AS ing_fem,
       (t.qt_ing_preta + t.qt_ing_parda + t.qt_ing_indigena)::integer AS ing_ppi,
       t.qt_ing_cornd::integer                     AS ing_nd,
       (t.qt_ing - t.qt_ing_cornd)::integer        AS ing_decl,
       -- matriculados
       t.qt_mat::integer                           AS mat_tot,
       t.qt_mat_fem::integer                       AS mat_fem,
       (t.qt_mat_preta + t.qt_mat_parda + t.qt_mat_indigena)::integer AS mat_ppi,
       t.qt_mat_cornd::integer                     AS mat_nd,
       (t.qt_mat - t.qt_mat_cornd)::integer        AS mat_decl,
       -- concluintes
       t.qt_conc::integer                          AS conc_tot,
       t.qt_conc_fem::integer                      AS conc_fem,
       (t.qt_conc_preta + t.qt_conc_parda + t.qt_conc_indigena)::integer AS conc_ppi,
       t.qt_conc_cornd::integer                    AS conc_nd,
       (t.qt_conc - t.qt_conc_cornd)::integer      AS conc_decl,
       -- variáveis de tempo (Etapa-base, item 4)
       (t.nu_ano_censo - 2012)::integer            AS ano_c,
       (t.nu_ano_censo >= 2020)::integer           AS pos2020,
       greatest(0, t.nu_ano_censo - 2019)::integer AS tempo_pos2020
FROM public.censo_pr_2012_2022 t
JOIN item2.ref_municipios_ibge r ON r.co_municipio_ibge = t.co_municipio;
ALTER TABLE etapa2.painel_curso ADD PRIMARY KEY (cod_curso, ano);
CREATE INDEX ON etapa2.painel_curso (ano);

-- ---------------------------------------------------------------------
-- 2. Consistência (cada linha deve ter resultado esperado = 0)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS etapa2.validacao_painel;
CREATE TABLE etapa2.validacao_painel AS
SELECT * FROM (VALUES
  (1,  'Linhas do painel (esperado 26.968)',            (SELECT count(*) FROM etapa2.painel_curso)),
  (2,  'Linhas perdidas na junção com o IBGE',          (SELECT count(*) FROM public.censo_pr_2012_2022) - (SELECT count(*) FROM etapa2.painel_curso)),
  (3,  'Valores ausentes nas contagens usadas',         (SELECT count(*) FROM etapa2.painel_curso WHERE ing_tot IS NULL OR ing_fem IS NULL OR ing_ppi IS NULL OR ing_nd IS NULL OR mat_tot IS NULL OR mat_fem IS NULL OR mat_ppi IS NULL OR mat_nd IS NULL OR conc_tot IS NULL OR conc_fem IS NULL OR conc_ppi IS NULL OR conc_nd IS NULL)),
  (4,  'Feminino > total (ing/mat/conc)',              (SELECT count(*) FROM etapa2.painel_curso WHERE ing_fem > ing_tot OR mat_fem > mat_tot OR conc_fem > conc_tot)),
  (5,  'PPI > declarados (ing/mat/conc)',              (SELECT count(*) FROM etapa2.painel_curso WHERE ing_ppi > ing_decl OR mat_ppi > mat_decl OR conc_ppi > conc_decl)),
  (6,  'Sem declaração > total',                       (SELECT count(*) FROM etapa2.painel_curso WHERE ing_nd > ing_tot OR mat_nd > mat_tot OR conc_nd > conc_tot)),
  (7,  'Área do conhecimento ausente',                 (SELECT count(*) FROM etapa2.painel_curso WHERE area IS NULL)),
  (8,  'Mesorregião ausente',                          (SELECT count(*) FROM etapa2.painel_curso WHERE mesorregiao IS NULL)),
  (9,  'Rede ausente',                                 (SELECT count(*) FROM etapa2.painel_curso WHERE rede IS NULL)),
  (10, 'Linhas com mat_tot = 0 (saem do modelo de matrículas)',  (SELECT count(*) FROM etapa2.painel_curso WHERE mat_tot = 0)),
  (11, 'Linhas com ing_tot = 0 (saem do modelo de ingressantes)', (SELECT count(*) FROM etapa2.painel_curso WHERE ing_tot = 0)),
  (12, 'Linhas com conc_tot = 0 (saem do modelo de concluintes)', (SELECT count(*) FROM etapa2.painel_curso WHERE conc_tot = 0)),
  (13, 'Nº de áreas gerais distintas (informativo)',   (SELECT count(DISTINCT area) FROM etapa2.painel_curso)),
  (14, 'Cursos distintos (informativo)',                (SELECT count(DISTINCT cod_curso) FROM etapa2.painel_curso)),
  (15, 'Mesorregiões distintas (esperado 10)',          (SELECT count(DISTINCT mesorregiao) FROM etapa2.painel_curso))
) AS v(ordem, checagem, resultado);

-- Áreas por ano (comparabilidade da classificação: Etapa-base, item 5)
DROP VIEW IF EXISTS etapa2.v_areas_por_ano;
CREATE VIEW etapa2.v_areas_por_ano AS
SELECT area, ano, count(*) AS n_linhas, sum(ing_tot) AS ing
FROM etapa2.painel_curso GROUP BY area, ano ORDER BY area, ano;

-- ---------------------------------------------------------------------
-- 3. Séries anuais agregadas (Etapa descritiva)
--    tx_*_fem = mulheres por 1.000 estudantes (denominador: total)
--    tx_*_ppi = PPI por 1.000 estudantes que declararam raça/cor
--    var_*    = variação % anual da taxa; var_acum = (taxa_t / taxa_2012 - 1)
--    razao_conc_ing4 = concluintes em t / ingressantes em t-4 (indicador agregado,
--                       não é taxa de conclusão de indivíduos)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION etapa2.criar_serie(nome text, colunas text) RETURNS void AS $f$
BEGIN
  EXECUTE format('DROP TABLE IF EXISTS etapa2.%I', nome);
  EXECUTE format($q$
    CREATE TABLE etapa2.%1$I AS
    WITH s AS (
      SELECT ano %2$s,
             sum(ing_tot) ing_tot, sum(ing_fem) ing_fem, sum(ing_ppi) ing_ppi, sum(ing_decl) ing_decl, sum(ing_nd) ing_nd,
             sum(mat_tot) mat_tot, sum(mat_fem) mat_fem, sum(mat_ppi) mat_ppi, sum(mat_decl) mat_decl, sum(mat_nd) mat_nd,
             sum(conc_tot) conc_tot, sum(conc_fem) conc_fem, sum(conc_ppi) conc_ppi, sum(conc_decl) conc_decl, sum(conc_nd) conc_nd
      FROM etapa2.painel_curso GROUP BY ano %2$s),
    t AS (
      SELECT s.*,
             1000.0 * ing_fem  / NULLIF(ing_tot, 0)   AS tx_ing_fem,
             1000.0 * mat_fem  / NULLIF(mat_tot, 0)   AS tx_mat_fem,
             1000.0 * conc_fem / NULLIF(conc_tot, 0)  AS tx_conc_fem,
             1000.0 * ing_ppi  / NULLIF(ing_decl, 0)  AS tx_ing_ppi,
             1000.0 * mat_ppi  / NULLIF(mat_decl, 0)  AS tx_mat_ppi,
             1000.0 * conc_ppi / NULLIF(conc_decl, 0) AS tx_conc_ppi
      FROM s)
    SELECT t.*,
           round((100 * (tx_ing_fem  / NULLIF(lag(tx_ing_fem)  OVER w, 0) - 1))::numeric, 2) AS var_ing_fem,
           round((100 * (tx_mat_fem  / NULLIF(lag(tx_mat_fem)  OVER w, 0) - 1))::numeric, 2) AS var_mat_fem,
           round((100 * (tx_conc_fem / NULLIF(lag(tx_conc_fem) OVER w, 0) - 1))::numeric, 2) AS var_conc_fem,
           round((100 * (tx_ing_ppi  / NULLIF(lag(tx_ing_ppi)  OVER w, 0) - 1))::numeric, 2) AS var_ing_ppi,
           round((100 * (tx_mat_ppi  / NULLIF(lag(tx_mat_ppi)  OVER w, 0) - 1))::numeric, 2) AS var_mat_ppi,
           round((100 * (tx_conc_ppi / NULLIF(lag(tx_conc_ppi) OVER w, 0) - 1))::numeric, 2) AS var_conc_ppi,
           round((100 * (tx_ing_fem  / NULLIF(first_value(tx_ing_fem)  OVER w2, 0) - 1))::numeric, 2) AS acum_ing_fem,
           round((100 * (tx_mat_fem  / NULLIF(first_value(tx_mat_fem)  OVER w2, 0) - 1))::numeric, 2) AS acum_mat_fem,
           round((100 * (tx_conc_fem / NULLIF(first_value(tx_conc_fem) OVER w2, 0) - 1))::numeric, 2) AS acum_conc_fem,
           round((100 * (tx_ing_ppi  / NULLIF(first_value(tx_ing_ppi)  OVER w2, 0) - 1))::numeric, 2) AS acum_ing_ppi,
           round((100 * (tx_mat_ppi  / NULLIF(first_value(tx_mat_ppi)  OVER w2, 0) - 1))::numeric, 2) AS acum_mat_ppi,
           round((100 * (tx_conc_ppi / NULLIF(first_value(tx_conc_ppi) OVER w2, 0) - 1))::numeric, 2) AS acum_conc_ppi,
           round((conc_tot::numeric / NULLIF(lag(ing_tot, 4) OVER w, 0)), 3) AS razao_conc_ing4
    FROM t
    WINDOW w  AS (%3$s ORDER BY ano),
           w2 AS (%3$s ORDER BY ano ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING)
    ORDER BY %4$s ano
  $q$, nome, colunas, CASE WHEN colunas = '' THEN '' ELSE 'PARTITION BY ' || ltrim(colunas, ', ') END,
       CASE WHEN colunas = '' THEN '' ELSE ltrim(colunas, ', ') || ',' END);
END $f$ LANGUAGE plpgsql;

SELECT etapa2.criar_serie('serie_ano', '');
SELECT etapa2.criar_serie('serie_area', ', area');
SELECT etapa2.criar_serie('serie_mesorregiao', ', mesorregiao');
SELECT etapa2.criar_serie('serie_rede', ', rede');

-- ---------------------------------------------------------------------
-- 4. Município x ano (desigualdade regional e análise espacial)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS etapa2.painel_mun_ano CASCADE;
CREATE TABLE etapa2.painel_mun_ano AS
SELECT ano, cod_municipio, municipio, mesorregiao,
       sum(ing_tot) ing_tot, sum(ing_fem) ing_fem, sum(ing_ppi) ing_ppi, sum(ing_decl) ing_decl,
       sum(mat_tot) mat_tot, sum(mat_fem) mat_fem, sum(mat_ppi) mat_ppi, sum(mat_decl) mat_decl,
       sum(conc_tot) conc_tot, sum(conc_fem) conc_fem, sum(conc_ppi) conc_ppi, sum(conc_decl) conc_decl
FROM etapa2.painel_curso
GROUP BY ano, cod_municipio, municipio, mesorregiao;
ALTER TABLE etapa2.painel_mun_ano ADD PRIMARY KEY (cod_municipio, ano);
