# =====================================================================
# Etapa 2 - gera sql/04c_censo2022_sexo.sql a partir de dados/censo2022_sexo_municipios_pr.csv
# Fonte: IBGE, Censo Demográfico 2022, SIDRA tabela 9514 (população residente por sexo e idade; total de idades),
# municípios do PR. Consulta usada (API SIDRA):
#   /values/t/9514/n6/in n3 41/v/93/p/2022/c2/4,5,6794/c287/100362/c286/113635
# Zero absoluto do SIDRA ('-') foi gravado como 0. Rodar na raiz do projeto.
# =====================================================================
suppressPackageStartupMessages(library(readr))
d <- read_csv("dados/censo2022_sexo_municipios_pr.csv", show_col_types = FALSE)
stopifnot(nrow(d) == 399, all(d$pop_homens + d$pop_mulheres == d$pop_total))
q <- function(x) paste0("'", gsub("'", "''", x), "'")
cab <- c(
  "-- =====================================================================",
  "-- 04c - ETAPA 2: População residente por sexo, Censo 2022 (IBGE)",
  "-- Fonte: SIDRA, tabela 9514 (variável 93), municípios do PR; arquivo de origem:",
  "-- dados/censo2022_sexo_municipios_pr.csv (399 linhas), gerado por R/etapa2_00_gera_sql_censo_sexo.R.",
  "-- Usado na razão de representação feminina: % mulheres entre estudantes ÷ % mulheres na população.",
  "-- =====================================================================",
  "CREATE SCHEMA IF NOT EXISTS etapa2;",
  "DROP TABLE IF EXISTS etapa2.censo2022_sexo_mun CASCADE;",
  "CREATE TABLE etapa2.censo2022_sexo_mun (",
  "  cod_municipio integer PRIMARY KEY, municipio text,",
  "  pop_total integer, pop_homens integer, pop_mulheres integer);",
  "INSERT INTO etapa2.censo2022_sexo_mun VALUES")
v <- sprintf("(%d, %s, %d, %d, %d)", d$cod_municipio, q(d$municipio), d$pop_total, d$pop_homens, d$pop_mulheres)
rod <- c("", "-- Conferência: 399 municípios, 11.444.380 habitantes, 51,27% de mulheres no PR",
         "SELECT count(*) AS municipios, sum(pop_total) AS pop_pr,",
         "       round(100.0 * sum(pop_mulheres) / sum(pop_total), 2) AS pct_mulheres_pr FROM etapa2.censo2022_sexo_mun;")
writeLines(c(cab, paste0(v, c(rep(",", length(v) - 1), ";")), rod), "sql/04c_censo2022_sexo.sql", useBytes = FALSE)
cat("Gerado sql/04c_censo2022_sexo.sql\n")
