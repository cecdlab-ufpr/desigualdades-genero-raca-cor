# =====================================================================
# Etapa 2 - (5) Desigualdade regional e razão de representação,
#           (6) Moran global e LISA de % feminino e % PPI
# Unidade: município (local de oferta do curso, não de residência do aluno).
# Dados: etapa2.painel_mun_ano e etapa2.censo2022_cor_mun (Censo 2022, SIDRA 9605).
# =====================================================================
source(if (file.exists("R/etapa2_funcoes.R")) "R/etapa2_funcoes.R" else
  "C:/Users/mathe/Downloads/BASE_TRABALHO/R/etapa2_funcoes.R")
suppressPackageStartupMessages({ library(sf); library(spdep); library(geobr) })
con <- conectar(); on.exit(dbDisconnect(con), add = TRUE)
set.seed(2026)

pm  <- dbGetQuery(con, "SELECT * FROM etapa2.painel_mun_ano") |> as_tibble()
cen <- dbGetQuery(con, "SELECT * FROM etapa2.censo2022_cor_mun") |> as_tibble()
stopifnot(nrow(cen) == 399, sum(cen$pop_total) == 11444380)

# ---------------------------------------------------------------------
# 5a. Índices de desigualdade entre municípios, por ano e desfecho
#   y_i = parcela dos estudantes do grupo (mulheres / PPI) no município i
#   p_i = parcela do total de estudantes (ou declarados) no município i
#   Theil T = sum y_i ln(y_i/p_i) = T_entre mesorregiões + T_dentro
#   Gini de concentração (Lorenz dos do grupo contra o total, ordenado pela taxa)
#   CV ponderado das taxas municipais (pesos = p_i)
# T = 0 quando o grupo se distribui como os estudantes; cresce com a concentração.
# ---------------------------------------------------------------------
indices <- function(d) {
  if (sum(d$ind) == 0) return(tibble())
  y <- d$ind / sum(d$ind); p <- d$tot / sum(d$tot)
  Tt <- sum(ifelse(y > 0, y * log(y / p), 0))
  reg <- d |> group_by(mesorregiao) |> summarise(Y = sum(ind) / sum(d$ind), P = sum(tot) / sum(d$tot), .groups = "drop")
  Te <- sum(ifelse(reg$Y > 0, reg$Y * log(reg$Y / reg$P), 0))
  o <- order(d$ind / d$tot); Pc <- cumsum(p[o]); Yc <- cumsum(y[o])
  gini <- 1 - sum(diff(c(0, Pc)) * (Yc + c(0, head(Yc, -1))))
  r <- d$ind / d$tot; rb <- sum(d$ind) / sum(d$tot)
  tibble(theil = Tt, theil_entre = Te, theil_dentro = Tt - Te,
         pct_entre = 100 * Te / Tt, gini = gini, cv_pond = sqrt(sum(p * (r - rb)^2)) / rb,
         n_municipios = nrow(d))
}
desig <- map_dfr(seq_len(nrow(desfechos)), function(i) {
  d <- desfechos[i, ]
  pm |> transmute(ano, mesorregiao, ind = .data[[d$num]], tot = .data[[d$den]]) |> filter(tot > 0) |>
    group_by(ano) |> group_modify(\(x, k) indices(x)) |> ungroup() |>
    mutate(desfecho = d$id, grupo = d$grupo, etapa = d$etapa, .before = 1)
})
salvar(desig, "05_desigualdade", con)

# 5b. Tendência da desigualdade (Mann-Kendall/Sen): convergência se os índices caem
desig_t <- desig |> pivot_longer(c(theil, gini, cv_pond), names_to = "indice", values_to = "valor") |>
  arrange(desfecho, indice, ano) |> group_by(desfecho, indice) |>
  group_modify(\(x, k) mann_kendall(x$valor)) |> ungroup()
salvar(desig_t, "05_desigualdade_tendencia", con)
print(desig_t |> mutate(across(where(is.numeric), \(x) round(x, 4))), n = Inf, width = Inf)

g <- desig |> filter(grupo == "PPI") |>
  pivot_longer(c(theil_entre, theil_dentro), names_to = "parte", values_to = "T") |>
  mutate(parte = recode(parte, theil_entre = "Entre mesorregiões", theil_dentro = "Dentro das mesorregiões")) |>
  ggplot(aes(ano, T, fill = parte)) + geom_col() +
  facet_wrap(~etapa, ncol = 3) + scale_x_continuous(breaks = seq(2012, 2022, 2)) +
  scale_fill_manual(values = c("#14365C", "#9DB9D5")) +
  labs(title = "Desigualdade na distribuição municipal do PPI (índice de Theil), 2012–2022",
       subtitle = "Decomposição entre e dentro das mesorregiões. 0 = PPI distribuído como o total de estudantes",
       x = NULL, y = "Índice de Theil", fill = NULL, caption = fonte) + tema
ggsave(file.path(pasta_saida, "fig_05_theil.png"), g, width = 8.5, height = 4.2, dpi = 150)

# ---------------------------------------------------------------------
# 5a'. Gênero: proporção de mulheres entre estudantes por município (como no relatório parcial 1)
#   Theil/Gini de mulheres contra o total é ~0 por construção (as mulheres são ~55% em quase
#   todo município), então a desigualdade de gênero é descrita pela distribuição da % de mulheres
#   entre municípios com >= 30 estudantes, comparada com a % de mulheres na população (Censo 2022).
# ---------------------------------------------------------------------
sexo <- dbGetQuery(con, "SELECT * FROM etapa2.censo2022_sexo_mun") |> as_tibble()
stopifnot(nrow(sexo) == 399, sum(sexo$pop_total) == 11444380)
pct_fem_pop_pr <- 100 * sum(sexo$pop_mulheres) / sum(sexo$pop_total)
fem_mun <- bind_rows(
  pm |> transmute(ano, cod_municipio, mesorregiao, etapa = "Ingressantes", fem = ing_fem, tot = ing_tot),
  pm |> transmute(ano, cod_municipio, mesorregiao, etapa = "Matriculados", fem = mat_fem, tot = mat_tot),
  pm |> transmute(ano, cod_municipio, mesorregiao, etapa = "Concluintes", fem = conc_fem, tot = conc_tot)) |>
  mutate(etapa = factor(etapa, c("Ingressantes", "Matriculados", "Concluintes")))
fem_disp <- fem_mun |> group_by(etapa, ano) |>
  summarise(pct_pr = 100 * sum(fem) / sum(tot), n_mun_total = sum(tot > 0), n_mun_30 = sum(tot >= 30),
            mediana = median(100 * fem[tot >= 30] / tot[tot >= 30]), q1 = quantile(100 * fem[tot >= 30] / tot[tot >= 30], .25),
            q3 = quantile(100 * fem[tot >= 30] / tot[tot >= 30], .75), dp = sd(100 * fem[tot >= 30] / tot[tot >= 30]),
            minimo = min(100 * fem[tot >= 30] / tot[tot >= 30]), maximo = max(100 * fem[tot >= 30] / tot[tot >= 30]),
            pct_pop_pr = pct_fem_pop_pr, .groups = "drop")
salvar(fem_disp, "05_fem_dispersao_municipal", con)
g <- fem_mun |> filter(tot >= 30) |> mutate(pct = 100 * fem / tot) |>
  ggplot(aes(factor(ano), pct)) +
  geom_hline(yintercept = pct_fem_pop_pr, linetype = 2, colour = "grey40") +
  geom_boxplot(fill = "#9DB9D5", outlier.colour = "#B5562B", outlier.size = 1) +
  geom_point(data = fem_disp, aes(y = pct_pr), shape = 18, size = 3, colour = "#B5562B") +
  facet_wrap(~etapa, ncol = 3) +
  scale_x_discrete(breaks = c(2012, 2014, 2016, 2018, 2020, 2022)) +
  labs(title = "Proporção de mulheres entre estudantes, por município, 2012–2022",
       subtitle = "Caixa: municípios com 30+ estudantes. Losango: Paraná. Tracejado: mulheres na população (51,3%)",
       x = NULL, y = "% de mulheres", caption = paste(fonte, "População: IBGE, Censo 2022.")) + tema
ggsave(file.path(pasta_saida, "fig_05_fem_municipios.png"), g, width = 8.5, height = 4.2, dpi = 150)

# ---------------------------------------------------------------------
# 5c. Razão de representação: % PPI entre estudantes declarados ÷ % PPI na população
#   (Censo 2022). RR > 1 = PPI sobre-representado no ensino superior da região.
#   Referência fixa em 2022: usa-se a população de 2022 para todos os anos como
#   aproximação (compara a evolução do numerador). Unidade: mesorregião e estado;
#   por município o estudante pode morar em outro município (viés de mobilidade).
# ---------------------------------------------------------------------
ref <- dbGetQuery(con, "SELECT cod_municipio, mesorregiao FROM etapa2.painel_mun_ano GROUP BY 1, 2")
meso_map <- dbGetQuery(con, "SELECT co_municipio_ibge AS cod_municipio, no_mesorregiao AS mesorregiao FROM item2.ref_municipios_ibge")
pop_meso <- cen |> inner_join(meso_map, by = "cod_municipio") |> group_by(mesorregiao) |>
  summarise(pop_decl = sum(pop_decl), pop_ppi = sum(pop_ppi), .groups = "drop") |>
  mutate(pct_ppi_pop = 100 * pop_ppi / pop_decl)
pop_pr <- tibble(mesorregiao = "Paraná", pop_decl = sum(pop_meso$pop_decl), pop_ppi = sum(pop_meso$pop_ppi)) |>
  mutate(pct_ppi_pop = 100 * pop_ppi / pop_decl)

sexo_meso <- sexo |> inner_join(meso_map, by = "cod_municipio") |> group_by(mesorregiao) |>
  summarise(pct_fem_pop = 100 * sum(pop_mulheres) / sum(pop_total), .groups = "drop")
sexo_pr <- tibble(mesorregiao = "Paraná", pct_fem_pop = pct_fem_pop_pr)
somas <- c("ing_ppi", "ing_decl", "mat_ppi", "mat_decl", "conc_ppi", "conc_decl", "ing_fem", "ing_tot", "mat_fem", "mat_tot", "conc_fem", "conc_tot")
rr <- bind_rows(
  pm |> group_by(ano, mesorregiao) |> summarise(across(all_of(somas), sum), .groups = "drop"),
  pm |> group_by(ano) |> summarise(across(all_of(somas), sum), .groups = "drop") |> mutate(mesorregiao = "Paraná")) |>
  inner_join(bind_rows(pop_meso, pop_pr), by = "mesorregiao") |>
  inner_join(bind_rows(sexo_meso, sexo_pr), by = "mesorregiao") |>
  mutate(pct_ppi_ing = 100 * ing_ppi / ing_decl, pct_ppi_mat = 100 * mat_ppi / mat_decl,
         pct_ppi_conc = 100 * conc_ppi / conc_decl,
         rr_ing = pct_ppi_ing / pct_ppi_pop, rr_mat = pct_ppi_mat / pct_ppi_pop, rr_conc = pct_ppi_conc / pct_ppi_pop,
         pct_fem_ing = 100 * ing_fem / ing_tot, pct_fem_mat = 100 * mat_fem / mat_tot, pct_fem_conc = 100 * conc_fem / conc_tot,
         rr_fem_ing = pct_fem_ing / pct_fem_pop, rr_fem_mat = pct_fem_mat / pct_fem_pop, rr_fem_conc = pct_fem_conc / pct_fem_pop)
salvar(rr, "05_razao_representacao", con)

ordem_meso <- rr |> filter(ano == 2022, mesorregiao != "Paraná") |> arrange(rr_mat) |> pull(mesorregiao)
g <- rr |> filter(ano %in% c(2012, 2017, 2022)) |>
  transmute(ano, mesorregiao, PPI = rr_mat, Feminino = rr_fem_mat) |>
  pivot_longer(c(PPI, Feminino), names_to = "grupo", values_to = "rr") |>
  mutate(grupo = factor(grupo, c("PPI", "Feminino")), mesorregiao = factor(curto(mesorregiao), curto(c(ordem_meso, "Paraná")))) |>
  ggplot(aes(rr, mesorregiao, colour = factor(ano))) +
  geom_vline(xintercept = 1, linetype = 2, colour = "grey50") + geom_point(size = 2.4) +
  scale_colour_manual(values = c("#9DB9D5", "#5B8DBE", "#B5562B")) +
  facet_wrap(~grupo, scales = "free_x") +
  labs(title = "Razão de representação entre matriculados, por mesorregião",
       subtitle = "% do grupo entre matriculados ÷ % do grupo na população (Censo 2022). PPI: entre declarados de cor. 1 = paridade",
       x = "Razão de representação", y = NULL, colour = "Ano", caption = paste(fonte, "População: IBGE, Censo 2022.")) + tema + theme(panel.spacing.x = unit(2, "lines"))
ggsave(file.path(pasta_saida, "fig_05_razao_representacao.png"), g, width = 11, height = 6, dpi = 150)

# ---------------------------------------------------------------------
# 6. Autocorrelação espacial: Moran global e LISA (municípios com >= 30 estudantes
#    no denominador; taxas suavizadas por Bayes empírico para reduzir a instabilidade
#    de pequenas frequências; 5 vizinhos mais próximos, como no relatório parcial)
# ---------------------------------------------------------------------
malha <- read_municipality(code_muni = "PR", year = 2022, showProgress = FALSE) |>
  mutate(cod_municipio = as.integer(code_muni))
meso <- read_meso_region(code_meso = "PR", year = 2020, showProgress = FALSE)

spatial <- function(ano_sel, num, den, rotulo, min_den = 30) {
  d <- pm |> filter(ano == ano_sel, .data[[den]] >= min_den) |>
    transmute(cod_municipio, ind = .data[[num]], tot = .data[[den]])
  m <- malha |> inner_join(d, by = "cod_municipio")
  eb <- EBest(m$ind, m$tot)
  m$tx_eb <- 100 * eb$estmm
  xy <- st_coordinates(st_point_on_surface(st_geometry(m)))
  w <- nb2listw(knn2nb(knearneigh(xy, k = 5)), style = "W")
  mi <- moran.mc(m$tx_eb, w, nsim = 999)
  lm <- localmoran_perm(m$tx_eb, w, nsim = 999)
  z <- as.numeric(scale(m$tx_eb)); lz <- lag.listw(w, z)
  p <- lm[, "Pr(z != E(Ii)) Sim"]
  m$cluster <- factor(case_when(p > .05 ~ "Não significativo", z > 0 & lz > 0 ~ "Alto-Alto",
                                z < 0 & lz < 0 ~ "Baixo-Baixo", z > 0 & lz < 0 ~ "Alto-Baixo",
                                TRUE ~ "Baixo-Alto"),
                      c("Alto-Alto", "Baixo-Baixo", "Alto-Baixo", "Baixo-Alto", "Não significativo"))
  list(moran = tibble(indicador = rotulo, ano = ano_sel, municipios = nrow(m), vizinhanca = "5 vizinhos mais próximos",
                      i_moran = unname(mi$statistic), p_valor = mi$p.value, permutacoes = 999),
       mapa = m |> mutate(indicador = rotulo, ano = ano_sel))
}
casos <- tribble(~ano, ~num, ~den, ~rotulo,
  2012, "ing_fem", "ing_tot", "% feminino · ingressantes", 2022, "ing_fem", "ing_tot", "% feminino · ingressantes",
  2012, "ing_ppi", "ing_decl", "% PPI · ingressantes",     2022, "ing_ppi", "ing_decl", "% PPI · ingressantes",
  2012, "mat_ppi", "mat_decl", "% PPI · matriculados",     2022, "mat_ppi", "mat_decl", "% PPI · matriculados")
sp <- pmap(casos, \(ano, num, den, rotulo) spatial(ano, num, den, rotulo))
moran <- map_dfr(sp, "moran") |> mutate(across(c(i_moran), \(x) round(x, 3)))
print(moran); salvar(moran, "06_moran", con)

lisa_tab <- map_dfr(sp, \(s) st_drop_geometry(s$mapa) |> select(indicador, ano, cod_municipio, ind, tot, tx_eb, cluster))
salvar(lisa_tab |> mutate(cluster = as.character(cluster)), "06_lisa_municipios", con)
salvar(lisa_tab |> count(indicador, ano, cluster, name = "municipios") |> mutate(cluster = as.character(cluster)),
       "06_lisa_resumo", con)

pal <- c("Alto-Alto" = "#14365C", "Baixo-Baixo" = "#9DB9D5", "Alto-Baixo" = "#B5562B",
         "Baixo-Alto" = "#F2B77C", "Não significativo" = "#EFEFEA")
mapas <- bind_rows(map(sp, "mapa"))
g <- ggplot() +
  geom_sf(data = malha, fill = "#F7F7F4", colour = "white", linewidth = .05) +
  geom_sf(data = mapas, aes(fill = cluster), colour = "white", linewidth = .05) +
  geom_sf(data = meso, fill = NA, colour = "grey25", linewidth = .3) +
  scale_fill_manual(values = pal, drop = FALSE) +
  facet_grid(ano ~ indicador) + theme_void(base_size = 11) +
  theme(plot.title = element_text(face = "bold"), strip.text = element_text(face = "bold"), legend.position = "bottom",
        plot.caption = element_text(hjust = 0, colour = "grey35")) +
  labs(title = "Clusters LISA, 2012 e 2022", fill = NULL,
       subtitle = "Taxas suavizadas por Bayes empírico; municípios com >= 30 estudantes no denominador; 5 vizinhos mais próximos",
       caption = paste(fonte, "Cinza claro: sem dados ou < 30 estudantes."))
ggsave(file.path(pasta_saida, "fig_06_lisa.png"), g, width = 12, height = 6.6, dpi = 150)
cat("\nConcluído. Arquivos em", pasta_saida, "\n")
