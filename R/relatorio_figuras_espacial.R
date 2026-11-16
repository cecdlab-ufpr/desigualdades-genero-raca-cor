# =====================================================================
# Relatório parcial - figuras, mapas e análise exploratória espacial
# (eixos 11, 12, 13 e 14 do roteiro)
# Lê as tabelas dos schemas item1, item2 e relatorio do banco "inep".
# Pré-requisito: sql/00 a sql/03 executados.
# Saídas: saidas/figuras/*.png e tabela relatorio.r13_moran no banco.
# =====================================================================
library(DBI)
library(RPostgres)
library(geobr)
library(sf)
library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)
library(spdep)

pasta_projeto <- "C:/Users/mathe/Downloads/BASE_TRABALHO"
pasta_fig     <- file.path(pasta_projeto, "saidas", "figuras")
dir.create(pasta_fig, recursive = TRUE, showWarnings = FALSE)

senha <- Sys.getenv("PGPASSWORD")
if (senha == "") senha <- rstudioapi::askForPassword("Senha do usuário postgres")
con <- dbConnect(RPostgres::Postgres(), host = "localhost", port = 5432,
                 dbname = "inep", user = "postgres", password = senha)

fonte <- "Fonte: INEP, Censo da Educação Superior 2012–2022 (cursos presenciais, PR). Elaboração própria."
tema  <- theme_minimal(base_size = 12) +
  theme(plot.title = element_text(face = "bold"), plot.caption = element_text(hjust = 0, colour = "grey35"),
        legend.position = "bottom", panel.grid.minor = element_blank())
salva <- function(p, nome, w = 9, h = 5.5) ggsave(file.path(pasta_fig, nome), p, width = w, height = h, dpi = 200, bg = "white")

# ---------------------------------------------------------------------
# 1. Séries temporais (eixo 11)
# ---------------------------------------------------------------------
serie <- dbGetQuery(con, "SELECT * FROM relatorio.r11_serie_temporal")
freq  <- dbGetQuery(con, "SELECT * FROM item1.freq_long")

p1 <- ggplot(serie, aes(ano, total, colour = etapa)) +
  geom_line(linewidth = 1) + geom_point(size = 2) +
  scale_y_continuous(labels = label_number(big.mark = ".", decimal.mark = ","), limits = c(0, NA)) +
  scale_x_continuous(breaks = 2012:2022) +
  scale_colour_manual(values = c(Ingressantes = "#1F5A96", Concluintes = "#D9822B")) +
  labs(title = "Ingressantes e concluintes, Paraná, 2012–2022", x = NULL, y = "Número de alunos",
       colour = NULL, caption = fonte) + tema
salva(p1, "01_serie_ingressantes_concluintes.png")

ind <- serie %>%
  select(etapa, ano, `% feminino` = pct_fem, `% PPI entre declarados` = pct_ppi_decl,
         `% sem declaração/informação de cor` = pct_cor_nd) %>%
  pivot_longer(-c(etapa, ano), names_to = "indicador", values_to = "pct")
p2 <- ggplot(ind, aes(ano, pct, colour = etapa)) +
  geom_line(linewidth = 1) + geom_point(size = 1.8) +
  facet_wrap(~indicador, scales = "free_y") +
  scale_x_continuous(breaks = c(2012, 2014, 2016, 2018, 2020, 2022)) +
  scale_colour_manual(values = c(Ingressantes = "#1F5A96", Concluintes = "#D9822B")) +
  labs(title = "Composição por gênero e raça/cor, Paraná, 2012–2022", x = NULL, y = "%",
       colour = NULL, caption = paste(fonte, "PPI = pretos, pardos e indígenas.")) + tema
salva(p2, "02_serie_indicadores.png", w = 11)

raca <- freq %>% filter(dimensao == "Raça/cor") %>%
  mutate(categoria = factor(categoria, levels = rev(c("Branca", "Preta", "Parda", "Amarela", "Indígena",
                                                       "Não declarada/sem informação"))))
p3 <- ggplot(raca, aes(ano, pct, fill = categoria)) +
  geom_col(width = 0.8) + facet_wrap(~factor(etapa, levels = c("Ingressantes", "Concluintes"))) +
  scale_x_continuous(breaks = c(2012, 2014, 2016, 2018, 2020, 2022)) +
  scale_fill_manual(values = c("Branca" = "#9DB9D5", "Preta" = "#1F3A5F", "Parda" = "#2F6DA8",
                               "Amarela" = "#E3B75B", "Indígena" = "#B5562B",
                               "Não declarada/sem informação" = "#C9C9C4")) +
  labs(title = "Distribuição por raça/cor, Paraná, 2012–2022", x = NULL, y = "% do total",
       fill = NULL, caption = fonte) + tema
salva(p3, "03_raca_cor_empilhado.png", w = 11)

# ---------------------------------------------------------------------
# 2. Comparação entre grupos (eixo 6)
# ---------------------------------------------------------------------
area <- dbGetQuery(con, "SELECT * FROM relatorio.r06b_area WHERE ing_2012 IS NOT NULL")
p4 <- ggplot(area, aes(x = reorder(area_geral, pct_fem_2022))) +
  geom_segment(aes(xend = area_geral, y = pct_fem_2012, yend = pct_fem_2022), colour = "grey60") +
  geom_point(aes(y = pct_fem_2012, colour = "2012"), size = 3) +
  geom_point(aes(y = pct_fem_2022, colour = "2022"), size = 3) +
  geom_hline(yintercept = 50, linetype = "dashed", colour = "grey40") +
  coord_flip() + scale_colour_manual(values = c("2012" = "#9DB9D5", "2022" = "#1F5A96")) +
  labs(title = "% feminino entre ingressantes por área geral (CINE)", x = NULL, y = "% feminino",
       colour = NULL, caption = fonte) + tema
salva(p4, "04_area_pct_feminino.png", w = 10)

rede <- dbGetQuery(con, "SELECT * FROM relatorio.r06a_rede")
p5 <- ggplot(rede, aes(ano, ing_pct_ppi_decl, colour = rede)) +
  geom_line(linewidth = 1) + geom_point(size = 2) +
  scale_x_continuous(breaks = 2012:2022) +
  scale_colour_manual(values = c("Pública" = "#1F5A96", "Privada" = "#D9822B")) +
  labs(title = "% PPI entre ingressantes que declararam cor, por rede", x = NULL, y = "%",
       colour = NULL, caption = fonte) + tema
salva(p5, "05_rede_pct_ppi.png")

# Medidas-resumo municipais (eixo 5): boxplot 2012 x 2022
painel <- dbGetQuery(con, "SELECT * FROM item2.mun_painel WHERE ano IN (2012, 2022)")
box <- painel %>% filter(ing_total - ing_cor_nd > 0) %>%
  select(ano, `% feminino` = ing_pct_fem, `% PPI (declarados)` = ing_pct_ppi_decl) %>%
  pivot_longer(-ano, names_to = "indicador", values_to = "pct")
p6 <- ggplot(box, aes(factor(ano), pct)) +
  geom_boxplot(fill = "#9DB9D5", outlier.colour = "#B5562B") +
  facet_wrap(~indicador, scales = "free_y") +
  labs(title = "Distribuição dos indicadores entre municípios com ingressantes",
       x = NULL, y = "%", caption = fonte) + tema
salva(p6, "06_boxplot_municipios.png")

# ---------------------------------------------------------------------
# 3. Mapas (eixo 13)
# ---------------------------------------------------------------------
malha <- read_municipality(code_muni = "PR", year = 2022, showProgress = FALSE) %>%
  mutate(co_municipio = as.integer(code_muni))
larga <- dbGetQuery(con, "SELECT * FROM item2.mun_2012_2022") %>% mutate(co_municipio = as.integer(co_municipio))
varm  <- dbGetQuery(con, "SELECT co_municipio, situacao FROM relatorio.r12b_variacao_municipal") %>%
  mutate(co_municipio = as.integer(co_municipio))
mapa  <- malha %>% select(co_municipio) %>% left_join(larga, by = "co_municipio") %>%
  left_join(varm, by = "co_municipio") %>%
  mutate(situacao = coalesce(situacao, "Sem ingressantes nos dois anos"))
stopifnot(nrow(mapa) == 399)
# contorno oficial das mesorregiões (a dissolução dos municípios deixa frestas)
meso  <- read_meso_region(code_meso = "PR", year = 2020, showProgress = FALSE)

classe_ing <- function(x) cut(x, c(-Inf, 0, 100, 500, 2000, 10000, Inf),
                              labels = c("0 (sem oferta)", "1–100", "101–500", "501–2.000", "2.001–10.000", "> 10.000"))
mapa <- mapa %>% mutate(cl_ing_2012 = classe_ing(ing_total_2012), cl_ing_2022 = classe_ing(ing_total_2022))
pal_ing <- c("0 (sem oferta)" = "#EFEFEA", "1–100" = "#D3E0EE", "101–500" = "#9DB9D5",
             "501–2.000" = "#5B8DBE", "2.001–10.000" = "#2F6DA8", "> 10.000" = "#14365C")
mapa_base <- function(var, titulo, pal, nome_leg, drop = FALSE) {
  ggplot(mapa) + geom_sf(aes(fill = .data[[var]]), colour = "white", linewidth = 0.05) +
    geom_sf(data = meso, fill = NA, colour = "grey25", linewidth = 0.35) +
    scale_fill_manual(values = pal, drop = drop, na.value = "#EFEFEA") +
    labs(title = titulo, fill = nome_leg, caption = paste(fonte, "Linhas escuras: mesorregiões IBGE.")) +
    theme_void(base_size = 12) + theme(plot.title = element_text(face = "bold"),
                                       plot.caption = element_text(hjust = 0, colour = "grey35"), legend.position = "right")
}
salva(mapa_base("cl_ing_2012", "Ingressantes por município, 2012", pal_ing, "Ingressantes"), "07_mapa_ing_2012.png", w = 9, h = 6)
salva(mapa_base("cl_ing_2022", "Ingressantes por município, 2022", pal_ing, "Ingressantes"), "08_mapa_ing_2022.png", w = 9, h = 6)

# % PPI entre declarados: só municípios com >= 30 ingressantes que declararam cor (pequenas frequências)
mapa <- mapa %>% mutate(
  decl_2022 = round(ing_total_2022 * (100 - coalesce(ing_pct_cor_nd_2022, 0)) / 100),
  cl_ppi_2022 = case_when(is.na(ing_pct_ppi_decl_2022) | decl_2022 < 30 ~ "Sem dado ou < 30 declarados",
                          ing_pct_ppi_decl_2022 < 15 ~ "< 15%", ing_pct_ppi_decl_2022 < 20 ~ "15–20%",
                          ing_pct_ppi_decl_2022 < 25 ~ "20–25%", ing_pct_ppi_decl_2022 < 30 ~ "25–30%",
                          TRUE ~ "≥ 30%"),
  cl_ppi_2022 = factor(cl_ppi_2022, levels = c("< 15%", "15–20%", "20–25%", "25–30%", "≥ 30%", "Sem dado ou < 30 declarados")))
pal_ppi <- c("< 15%" = "#FBE3C9", "15–20%" = "#F2B77C", "20–25%" = "#E08A3C", "25–30%" = "#B5562B",
             "≥ 30%" = "#7A2E14", "Sem dado ou < 30 declarados" = "#EFEFEA")
salva(mapa_base("cl_ppi_2022", "% PPI entre ingressantes que declararam cor, 2022", pal_ppi, NULL),
      "09_mapa_ppi_2022.png", w = 9, h = 6)

mapa <- mapa %>% mutate(situacao = factor(situacao, levels = c("Cresceu", "Reduziu", "Passou a ter ingressantes",
                                                              "Deixou de ter ingressantes", "Sem ingressantes nos dois anos")))
pal_sit <- c("Cresceu" = "#1F5A96", "Reduziu" = "#E08A3C", "Passou a ter ingressantes" = "#9DB9D5",
             "Deixou de ter ingressantes" = "#7A2E14", "Sem ingressantes nos dois anos" = "#EFEFEA")
salva(mapa_base("situacao", "Variação de ingressantes por município, 2012 → 2022", pal_sit, NULL),
      "10_mapa_variacao.png", w = 9, h = 6)

# ---------------------------------------------------------------------
# 4. Autocorrelação espacial (eixo 13): I de Moran global e LISA
#   (a) log(1 + ingressantes 2022), 399 municípios, contiguidade rainha
#   (b) % PPI entre declarados 2022, municípios com >= 30 declarados, 5 vizinhos mais próximos
# ---------------------------------------------------------------------
set.seed(2026)
nb_q  <- poly2nb(mapa, queen = TRUE)
w_q   <- nb2listw(nb_q, style = "W", zero.policy = TRUE)
x_ing <- log1p(mapa$ing_total_2022)
m_ing <- moran.mc(x_ing, w_q, nsim = 999, zero.policy = TRUE)

sub   <- mapa %>% filter(decl_2022 >= 30, !is.na(ing_pct_ppi_decl_2022))
coords <- st_coordinates(st_point_on_surface(st_geometry(sub)))
w_k   <- nb2listw(knn2nb(knearneigh(coords, k = 5)), style = "W")
m_ppi <- moran.mc(sub$ing_pct_ppi_decl_2022, w_k, nsim = 999)

moran <- data.frame(
  variavel   = c("log(1 + ingressantes 2022)", "% PPI entre declarados 2022"),
  unidades   = c(nrow(mapa), nrow(sub)),
  vizinhanca = c("Contiguidade rainha", "5 vizinhos mais próximos"),
  i_moran    = round(c(m_ing$statistic, m_ppi$statistic), 3),
  p_valor    = c(m_ing$p.value, m_ppi$p.value),
  permutacoes = 999
)
print(moran)
dbWriteTable(con, Id(schema = "relatorio", table = "r13_moran"), moran, overwrite = TRUE)

# LISA (Moran local) para ingressantes
lisa <- localmoran_perm(x_ing, w_q, nsim = 999, zero.policy = TRUE)
z    <- as.numeric(scale(x_ing)); lag_z <- lag.listw(w_q, z, zero.policy = TRUE)
p_l  <- lisa[, "Pr(z != E(Ii)) Sim"]
mapa$lisa <- factor(case_when(p_l > 0.05 ~ "Não significativo",
                              z > 0 & lag_z > 0 ~ "Alto-Alto", z < 0 & lag_z < 0 ~ "Baixo-Baixo",
                              z > 0 & lag_z < 0 ~ "Alto-Baixo", TRUE ~ "Baixo-Alto"),
                    levels = c("Alto-Alto", "Baixo-Baixo", "Alto-Baixo", "Baixo-Alto", "Não significativo"))
print(table(mapa$lisa))
lisa_tab <- st_drop_geometry(mapa) %>% count(lisa, name = "municipios") %>% mutate(lisa = as.character(lisa))
dbWriteTable(con, Id(schema = "relatorio", table = "r13_lisa_resumo"), lisa_tab, overwrite = TRUE)
dbWriteTable(con, Id(schema = "relatorio", table = "r13_lisa_municipios"),
             st_drop_geometry(mapa) %>% select(co_municipio, no_municipio, lisa) %>% mutate(lisa = as.character(lisa)),
             overwrite = TRUE)
pal_lisa <- c("Alto-Alto" = "#14365C", "Baixo-Baixo" = "#9DB9D5", "Alto-Baixo" = "#B5562B",
              "Baixo-Alto" = "#F2B77C", "Não significativo" = "#EFEFEA")
salva(mapa_base("lisa", paste0("Clusters LISA de ingressantes (log), 2022 — I de Moran = ",
                                format(round(m_ing$statistic, 3), decimal.mark = ",")),
                pal_lisa, NULL, drop = TRUE), "11_mapa_lisa.png", w = 9, h = 6)

st_write(mapa, file.path(pasta_projeto, "saidas", "mapa_relatorio.gpkg"), delete_dsn = TRUE, quiet = TRUE)
dbDisconnect(con)
cat("Figuras salvas em", pasta_fig, "\n")
