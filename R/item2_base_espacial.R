# =====================================================================
# ITEM 2 - Base espacial integrada (municípios do Paraná)
# Lê as tabelas preparadas no PostgreSQL (banco "inep", schema "item2"),
# lê a malha municipal oficial via geobr, valida a chave e faz a junção.
# Pré-requisito: scripts sql/01, sql/02a e sql/02b executados no banco.
# =====================================================================

# install.packages(c("DBI", "RPostgres", "geobr", "sf", "dplyr"))
library(DBI)
library(RPostgres)
library(geobr)
library(sf)
library(dplyr)

# Pasta do projeto (ajuste se a pasta BASE_TRABALHO estiver em outro lugar).
# As saídas são gravadas em <pasta_projeto>/saidas, qualquer que seja o diretório de trabalho.
pasta_projeto <- "C:/Users/mathe/Downloads/BASE_TRABALHO"
pasta_saidas  <- file.path(pasta_projeto, "saidas")

# ---------------------------------------------------------------------
# 1. Conexão com o banco (mesmo PostgreSQL usado no DBeaver)
#    A senha vem da variável de ambiente PGPASSWORD; se não existir, é pedida.
# ---------------------------------------------------------------------
senha <- Sys.getenv("PGPASSWORD")
if (senha == "") senha <- rstudioapi::askForPassword("Senha do usuário postgres")

con <- dbConnect(
  RPostgres::Postgres(),
  host = "localhost", port = 5432, dbname = "inep",
  user = "postgres", password = senha
)

validacao_sql <- dbGetQuery(con, "SELECT * FROM item2.validacao_chave ORDER BY ordem")
mun_2012_2022 <- dbGetQuery(con, "SELECT * FROM item2.mun_2012_2022")
mun_painel    <- dbGetQuery(con, "SELECT * FROM item2.mun_painel")
print(validacao_sql)

# ---------------------------------------------------------------------
# 2a. Malha municipal oficial do IBGE via geobr (Paraná)
# ---------------------------------------------------------------------
malha_pr <- read_municipality(code_muni = "PR", year = 2022, showProgress = FALSE)

# ---------------------------------------------------------------------
# 2b. Checagens da chave antes da junção
# ---------------------------------------------------------------------
checa_chave <- function(x, nome) {
  data.frame(
    base           = nome,
    classe         = class(x)[1],
    n              = length(x),
    digitos_min    = min(nchar(format(x, scientific = FALSE, trim = TRUE)), na.rm = TRUE),
    digitos_max    = max(nchar(format(x, scientific = FALSE, trim = TRUE)), na.rm = TRUE),
    ausentes       = sum(is.na(x)),
    duplicados     = sum(duplicated(x))
  )
}

# padroniza a chave como inteiro nas duas bases (geobr traz code_muni como numeric)
malha_pr      <- malha_pr      %>% mutate(co_municipio = as.integer(code_muni))
mun_2012_2022 <- mun_2012_2022 %>% mutate(co_municipio = as.integer(co_municipio))

checagens <- rbind(
  checa_chave(malha_pr$co_municipio,      "geobr (IBGE)"),
  checa_chave(mun_2012_2022$co_municipio, "banco inep")
)
print(checagens)

# correspondência entre os códigos das duas bases
so_na_malha <- setdiff(malha_pr$co_municipio, mun_2012_2022$co_municipio)
so_no_banco <- setdiff(mun_2012_2022$co_municipio, malha_pr$co_municipio)
cat("Códigos só na malha:", length(so_na_malha), "| Códigos só no banco:", length(so_no_banco), "\n")

# ---------------------------------------------------------------------
# Junção (malha à esquerda, para manter todos os polígonos)
# ---------------------------------------------------------------------
base_espacial <- malha_pr %>%
  select(co_municipio, name_muni) %>%   # a geometria acompanha automaticamente (sf)
  left_join(mun_2012_2022, by = "co_municipio")

# ---------------------------------------------------------------------
# 2c. Validação: os 399 municípios permanecem?
# ---------------------------------------------------------------------
stopifnot(
  nrow(base_espacial) == 399,
  n_distinct(base_espacial$co_municipio) == 399,
  sum(is.na(base_espacial$no_municipio)) == 0,     # todo polígono encontrou seu registro
  length(so_na_malha) == 0, length(so_no_banco) == 0
)
cat("Junção validada: 399 municípios, sem perdas nem duplicações.\n")

# ---------------------------------------------------------------------
# Exportação (GeoPackage para R/QGIS; Shapefile para o GeoDa)
# ---------------------------------------------------------------------
dir.create(pasta_saidas, showWarnings = FALSE)
st_write(base_espacial, file.path(pasta_saidas, "base_espacial_pr.gpkg"), delete_dsn = TRUE, quiet = TRUE)

# Shapefile limita nomes de coluna a 10 caracteres: renomeia com nomes curtos
# e salva o dicionário (nome curto -> nome original) ao lado.
nomes_shp <- c(
  cod_mun   = "co_municipio",            nome      = "no_municipio",
  mesorreg  = "no_mesorregiao",          reg_inter = "no_regiao_intermediaria",
  ofer12    = "tem_oferta_2012",         ofer22    = "tem_oferta_2022",
  ing12     = "ing_total_2012",          ing22     = "ing_total_2022",
  ingFem12  = "ing_pct_fem_2012",        ingFem22  = "ing_pct_fem_2022",
  ingPPI12  = "ing_pct_ppi_2012",        ingPPI22  = "ing_pct_ppi_2022",
  ingPPId12 = "ing_pct_ppi_decl_2012",   ingPPId22 = "ing_pct_ppi_decl_2022",
  ingND12   = "ing_pct_cor_nd_2012",     ingND22   = "ing_pct_cor_nd_2022",
  conc12    = "conc_total_2012",         conc22    = "conc_total_2022",
  concFem12 = "conc_pct_fem_2012",       concFem22 = "conc_pct_fem_2022",
  concPPI12 = "conc_pct_ppi_2012",       concPPI22 = "conc_pct_ppi_2022",
  concPPId12= "conc_pct_ppi_decl_2012",  concPPId22= "conc_pct_ppi_decl_2022",
  concND12  = "conc_pct_cor_nd_2012",    concND22  = "conc_pct_cor_nd_2022",
  ingTot    = "ing_total_periodo",       concTot   = "conc_total_periodo",
  ingFemP   = "ing_pct_fem_periodo",     ingPPIP   = "ing_pct_ppi_periodo"
)
base_shp <- base_espacial %>%
  select(all_of(nomes_shp)) %>%
  mutate(across(c(ofer12, ofer22), as.integer))   # lógico -> 0/1 (shapefile não tem booleano)
st_write(base_shp, file.path(pasta_saidas, "base_espacial_pr.shp"), delete_dsn = TRUE, quiet = TRUE,
         layer_options = "ENCODING=UTF-8")
write.csv(data.frame(nome_shp = names(nomes_shp), nome_original = unname(nomes_shp)),
          file.path(pasta_saidas, "dicionario_shp.csv"), row.names = FALSE, fileEncoding = "UTF-8")

# Painel completo (399 x 11 anos) com geometria, se precisar de mapas por ano
painel_espacial <- malha_pr %>%
  select(co_municipio) %>%
  left_join(mun_painel %>% mutate(co_municipio = as.integer(co_municipio)), by = "co_municipio")
stopifnot(nrow(painel_espacial) == 399 * 11)

dbDisconnect(con)
