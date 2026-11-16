# =====================================================================
# Etapa 2 - (1) Descritiva, (2) Joinpoint/Mann-Kendall, (3) ITS agregada
# Desfechos: % feminino e % PPI (entre declarados) de ingressantes, matriculados
# e concluintes. Dados: tabelas etapa2.serie_* criadas por sql/04b.
# Saídas: saidas/etapa2/*.csv, saidas/etapa2/fig_*.png e tabelas etapa2.res_* no banco.
# =====================================================================
source(if (file.exists("R/etapa2_funcoes.R")) "R/etapa2_funcoes.R" else
  "C:/Users/mathe/Downloads/BASE_TRABALHO/R/etapa2_funcoes.R")
con <- conectar(); on.exit(dbDisconnect(con), add = TRUE)

ler <- function(tab) dbGetQuery(con, paste0("SELECT * FROM etapa2.", tab, " ORDER BY 1, 2")) |> as_tibble()
s_ano  <- dbGetQuery(con, "SELECT * FROM etapa2.serie_ano ORDER BY ano") |> as_tibble()
s_area <- dbGetQuery(con, "SELECT * FROM etapa2.serie_area ORDER BY area, ano") |> as_tibble()
s_mes  <- dbGetQuery(con, "SELECT * FROM etapa2.serie_mesorregiao ORDER BY mesorregiao, ano") |> as_tibble()
s_rede <- dbGetQuery(con, "SELECT * FROM etapa2.serie_rede ORDER BY rede, ano") |> as_tibble()
cat("Anos:", paste(s_ano$ano, collapse = " "), "\n")

# Áreas com poucos estudantes ou observadas só em alguns anos (ex.: programas básicos, só 2022)
areas_ok <- s_area |> group_by(area) |> filter(n() == 11, min(ing_tot) >= 50) |> pull(area) |> unique()
cat("Áreas analisadas:", length(areas_ok), "de", n_distinct(s_area$area), "\n")
s_area <- filter(s_area, area %in% areas_ok)

series <- list(Paraná = mutate(s_ano, nivel = "Paraná", grupo_nome = "Paraná"),
               Área   = mutate(s_area, nivel = "Área", grupo_nome = area),
               Mesorregião = mutate(s_mes, nivel = "Mesorregião", grupo_nome = mesorregiao),
               Rede   = mutate(s_rede, nivel = "Rede", grupo_nome = rede)) |>
  map(\(x) select(x, any_of(c("nivel", "grupo_nome", "ano")), everything(), -any_of(c("area", "mesorregiao", "rede")))) |>
  bind_rows()

# ---------------------------------------------------------------------
# 1. Descritiva: taxas por 1.000, variação anual e acumulada, razão t-4
# ---------------------------------------------------------------------
desc <- series |>
  select(nivel, grupo_nome, ano, ing_tot, ing_fem, ing_ppi, ing_decl, ing_nd, mat_tot, mat_fem,
         mat_ppi, mat_decl, conc_tot, conc_fem, conc_ppi, conc_decl, starts_with("tx_"),
         starts_with("var_"), starts_with("acum_"), razao_conc_ing4)
salvar(desc, "01_descritiva_series", con)

# Resumo 2012 x 2022 por grupo (variação absoluta em taxa e acumulada)
resumo <- desc |> filter(ano %in% c(2012, 2022)) |>
  pivot_longer(starts_with("tx_"), names_to = "indicador", values_to = "taxa") |>
  select(nivel, grupo_nome, ano, indicador, taxa) |>
  pivot_wider(names_from = ano, values_from = taxa, names_prefix = "tx_") |>
  mutate(var_abs = tx_2022 - tx_2012, var_pct = 100 * (tx_2022 / tx_2012 - 1))
salvar(resumo, "01_resumo_2012_2022", con)

rot_ind <- c(tx_ing_fem = "Feminino · ingressantes", tx_mat_fem = "Feminino · matriculados",
             tx_conc_fem = "Feminino · concluintes", tx_ing_ppi = "PPI · ingressantes",
             tx_mat_ppi = "PPI · matriculados", tx_conc_ppi = "PPI · concluintes")

grafico_linhas <- function(nivel_sel, grupo_sel, arquivo, titulo, w = 12, h = 7) {
  d <- desc |> filter(nivel == nivel_sel) |>
    pivot_longer(starts_with("tx_"), names_to = "indicador", values_to = "taxa") |>
    filter(startsWith(indicador, "tx_"), grepl(grupo_sel, indicador)) |>
    mutate(etapa = factor(sub(" · .*", "", rot_ind[indicador]), unique(sub(" · .*", "", rot_ind))),
           et = sub(".* · ", "", rot_ind[indicador]))
  g <- ggplot(d, aes(ano, taxa, colour = curto(grupo_nome), group = grupo_nome)) +
    geom_line(linewidth = .8) + geom_point(size = 1.2) +
    facet_wrap(~et, scales = "free_y") + scale_x_continuous(breaks = seq(2012, 2022, 2)) +
    labs(title = titulo, x = NULL, colour = NULL, caption = fonte,
         y = if (grupo_sel == "fem") "Mulheres por 1.000 estudantes" else "PPI por 1.000 que declararam cor/raça") + tema +
    guides(colour = guide_legend(nrow = if (nivel_sel == "Área") 5 else 2, byrow = FALSE)) + theme(legend.text = element_text(size = 9))
  ggsave(file.path(pasta_saida, arquivo), g, width = w, height = h, dpi = 150)
}
for (n in c("Área", "Mesorregião", "Rede")) for (gs in c("fem", "ppi"))
  grafico_linhas(n, gs, sprintf("fig_01_%s_%s.png", gs, tolower(chartr("ÁÃ", "AA", n))),
                 sprintf("%s por %s, 2012–2022", if (gs == "fem") "Mulheres" else "PPI entre declarados", tolower(n)))
grafico_linhas("Paraná", "fem", "fig_01_fem_parana.png", "Mulheres entre estudantes, Paraná 2012–2022", 11, 4.5)
grafico_linhas("Paraná", "ppi", "fig_01_ppi_parana.png", "PPI entre declarados, Paraná 2012–2022", 11, 4.5)

# ---------------------------------------------------------------------
# 2. Tendência temporal: Joinpoint (APC/AAPC) + Mann-Kendall/Sen
# ---------------------------------------------------------------------
jp <- map_dfr(seq_len(nrow(desfechos)), function(i) {
  d <- desfechos[i, ]
  series |> group_by(nivel, grupo_nome) |>
    group_modify(\(x, k) joinpoint(x, d$num, d$den)) |> ungroup() |>
    mutate(desfecho = d$id, grupo = d$grupo, etapa = d$etapa, .before = 1)
})
salvar(jp, "02_joinpoint", con)

mk <- map_dfr(seq_len(nrow(desfechos)), function(i) {
  d <- desfechos[i, ]
  series |> arrange(nivel, grupo_nome, ano) |> group_by(nivel, grupo_nome) |>
    group_modify(\(x, k) mann_kendall(x[[d$tx]])) |> ungroup() |>
    mutate(desfecho = d$id, .before = 1)
})
salvar(mk, "02_mann_kendall", con)

# Concordância APC x Mann-Kendall (direção)
conc <- jp |> select(desfecho, nivel, grupo_nome, AAPC, AAPC_inf, AAPC_sup, p_tendencia, joinpoint) |>
  inner_join(mk, by = c("desfecho", "nivel", "grupo_nome")) |>
  mutate(concorda = sign(AAPC) == sign(sen_por_ano) | p_mk >= 0.05)
salvar(conc, "02_apc_vs_mk", con)
cat("\nAPC no Paraná:\n"); print(filter(jp, nivel == "Paraná") |>
  select(desfecho, APC_periodo, APC_periodo_inf, APC_periodo_sup, p_davies, joinpoint, AAPC), width = Inf)

# Gráfico de APC com IC95% (AAPC) por área e mesorregião, PPI e feminino
g_apc <- jp |> filter(nivel %in% c("Área", "Mesorregião"), etapa == "Matriculados") |>
  ggplot(aes(AAPC, reorder(curto(grupo_nome), AAPC), colour = nivel)) +
  geom_vline(xintercept = 0, linetype = 2, colour = "grey50") +
  geom_pointrange(aes(xmin = AAPC_inf, xmax = AAPC_sup), size = .4) +
  facet_wrap(~grupo, scales = "free_x") +
  labs(title = "AAPC das matrículas por área, rede e mesorregião", subtitle = "Joinpoint, variação % média anual com IC95%",
       x = "AAPC (% ao ano, IC95%)", y = NULL, colour = NULL, caption = fonte) + tema
ggsave(file.path(pasta_saida, "fig_02_aapc_matriculados.png"), g_apc, width = 10, height = 7.4, dpi = 150)

# ---------------------------------------------------------------------
# 3. Série temporal interrompida (agregada, Paraná): pandemia em 2020
#    log(taxa) = b0 + b1*tempo + b2*pos + b3*tempo_pos (quasi-Poisson + offset)
#    Com 11 pontos o poder é baixo: a ITS principal está no GLMM (script 02).
# ---------------------------------------------------------------------
its <- map_dfr(seq_len(nrow(desfechos)), function(i) {
  d <- desfechos[i, ]
  s <- s_ano |> mutate(ano_c = ano - ANO_BASE, pos = as.integer(ano >= ANO_INTERV),
                       tempo_pos = pmax(0, ano - (ANO_INTERV - 1)))
  m <- glm(as.formula(paste0(d$num, " ~ ano_c + pos + tempo_pos + offset(log(", d$den, "))")),
           family = quasipoisson, data = s)
  r <- residuals(m, type = "pearson")
  ci <- suppressMessages(confint.default(m))
  tibble(termo = names(coef(m)), RR = exp(coef(m)), IC95_inf = exp(ci[, 1]), IC95_sup = exp(ci[, 2]),
         p = summary(m)$coefficients[, 4], acf_lag1 = acf(r, plot = FALSE)$acf[2],
         dispersao = summary(m)$dispersion) |>
    mutate(desfecho = d$id, .before = 1)
})
salvar(its, "03_its_agregada", con)
cat("\nITS agregada (pandemia 2020):\n"); print(filter(its, termo %in% c("pos", "tempo_pos")), width = Inf)

# Valores ajustados x observados, para o gráfico da ITS
pred <- map_dfr(seq_len(nrow(desfechos)), function(i) {
  d <- desfechos[i, ]
  s <- s_ano |> mutate(ano_c = ano - ANO_BASE, pos = as.integer(ano >= ANO_INTERV),
                       tempo_pos = pmax(0, ano - (ANO_INTERV - 1)))
  m <- glm(as.formula(paste0(d$num, " ~ ano_c + pos + tempo_pos + offset(log(", d$den, "))")),
           family = quasipoisson, data = s)
  cf <- s |> mutate(pos = 0L, tempo_pos = 0)
  tibble(desfecho = d$id, etapa = d$etapa, grupo = d$grupo, ano = s$ano,
         observado = s[[d$tx]], ajustado = 1000 * fitted(m) / s[[d$den]],
         contrafactual = 1000 * predict(m, newdata = mutate(cf, !!d$den := s[[d$den]]), type = "response") / s[[d$den]])
})
g_its <- ggplot(pred, aes(ano)) +
  geom_point(aes(y = observado), colour = "grey30") +
  geom_line(aes(y = ajustado), colour = "#14365C", linewidth = .9) +
  geom_line(aes(y = contrafactual), colour = "#B5562B", linetype = 2) +
  geom_vline(xintercept = ANO_INTERV - .5, colour = "grey60") +
  facet_wrap(~ paste(grupo, "·", etapa), scales = "free_y", ncol = 3) + scale_x_continuous(breaks = seq(2012, 2022, 4)) +
  labs(title = "Série interrompida: efeito da pandemia (2020) sobre as taxas por 1.000",
       subtitle = "Linha azul: modelo ajustado; tracejada: tendência pré-2020 projetada",
       x = NULL, y = "Por 1.000 (feminino: do total; PPI: dos declarados)", caption = fonte) + tema
ggsave(file.path(pasta_saida, "fig_03_its_agregada.png"), g_its, width = 12, height = 6.5, dpi = 150)
cat("\nConcluído. Arquivos em", pasta_saida, "\n")
