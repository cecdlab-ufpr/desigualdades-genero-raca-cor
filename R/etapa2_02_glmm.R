# =====================================================================
# Etapa 2 - (4) GLMM Binomial Negativo multinível, um modelo por desfecho
#   y ~ ano_c * area + ano_c * mesorregiao [+ prop_nd] + offset(log(den)) + (1 | municipio/curso)
# Seis desfechos: feminino e PPI x ingressantes, matriculados, concluintes.
# Passos do roteiro: Poisson -> sobredispersão (DHARMa) -> NB -> excesso de zeros (testZeroInflation; ZINB dispensado por custo e ganho mínimo de AIC)
# -> diagnóstico -> IRR/ICC -> APC por área e mesorregião (emtrends) -> ITS 2020 no painel
# -> sensibilidade (proporção sem declaração) -> AR(1).
# Dados: etapa2.painel_curso (curso x ano). Tempo de execução: algumas dezenas de minutos.
# =====================================================================
source(if (file.exists("R/etapa2_funcoes.R")) "R/etapa2_funcoes.R" else
  "C:/Users/mathe/Downloads/BASE_TRABALHO/R/etapa2_funcoes.R")
suppressPackageStartupMessages({ library(glmmTMB); library(DHARMa); library(emmeans)
                                 library(broom.mixed); library(performance) })
con <- conectar(); on.exit(dbDisconnect(con), add = TRUE)

ctl <- glmmTMBControl(optCtrl = list(iter.max = 3000, eval.max = 3000))
RODAR_AR1 <- Sys.getenv("AR1", "0") == "1"   # AR(1) por curso (robustez, lento): AR1=1 para ligar
DESFECHOS_RODAR <- if (nzchar(Sys.getenv("DESFECHOS"))) strsplit(Sys.getenv("DESFECHOS"), ",")[[1]] else desfechos$id   # ex.: DESFECHOS=ppi_mat

painel <- dbGetQuery(con, "SELECT * FROM etapa2.painel_curso") |> as_tibble()

# Áreas observadas nos 11 anos (programas básicos/ABI só existem em 2022: interação inestimável)
areas_ok <- painel |> group_by(area, ano) |> summarise(n = n(), .groups = "drop") |>
  count(area) |> filter(n == 11) |> pull(area)
cat("Áreas no modelo:", length(areas_ok), " | excluídas:", paste(setdiff(unique(painel$area), areas_ok), collapse = "; "), "\n")
ref_area <- painel |> filter(area %in% areas_ok) |> count(area, wt = ing_tot, sort = TRUE) |> slice(1) |> pull(area)
ref_mes  <- "Metropolitana de Curitiba"

dados <- painel |> filter(area %in% areas_ok) |>
  mutate(municipio = factor(cod_municipio), cod_curso = factor(cod_curso),
         area = relevel(factor(area), ref_area),
         mesorregiao = relevel(factor(mesorregiao), ref_mes),
         ano_f = factor(ano))
cat("Referências: área =", ref_area, "| mesorregião =", ref_mes, "\n")

diag_modelo <- function(m) {
  r <- simulateResiduals(m, n = 100, seed = 42)
  tibble(dispersao_p = testDispersion(r, plot = FALSE)$p.value,
         zeros_p = testZeroInflation(r, plot = FALSE)$p.value,
         uniformidade_p = testUniformity(r, plot = FALSE)$p.value,
         outliers_p = testOutliers(r, plot = FALSE)$p.value)
}

ajusta <- function(d_id) {
  d <- desfechos |> filter(id == d_id)
  y <- d$num; den <- d$den
  base <- dados |> filter(.data[[den]] > 0)                     # exclui total = 0
  base$prop_nd <- with(base, switch(substr(y, 1, 3),            # sensibilidade: % sem declaração
                  ing = ing_nd / ing_tot, mat = mat_nd / mat_tot, con = conc_nd / conc_tot))
  # FEM é proporção alta (~55%): o Poisson/NB superestima a variância (subdispersão no DHARMa),
  # então o modelo final é o Binomial (mulheres em total de estudantes), com efeitos em OR (chances).
  # PPI (~20%, contagem com offset de declarados) segue o roteiro: Poisson -> NB.
  bin <- d$grupo == "Feminino"
  f_pois_txt <- paste0(y, " ~ ano_c * area + ano_c * mesorregiao + offset(log(", den,
                       ")) + (1 | municipio/cod_curso)")
  f_txt <- if (bin) paste0("cbind(", y, ", ", den, " - ", y, ") ~ ano_c * area + ano_c * mesorregiao + (1 | municipio/cod_curso)") else f_pois_txt
  f <- as.formula(f_txt)
  cat("\n=====", d_id, "| n =", nrow(base), "| fórmula:", f_txt, "\n")

  m_p  <- glmmTMB(as.formula(f_pois_txt), family = poisson, data = base, control = ctl)
  if (bin) {
    m_nb <- NULL
    cand <- list(Poisson = m_p, Binomial = glmmTMB(f, family = binomial, data = base, control = ctl))
    escolhido <- "Binomial"
  } else {
    m_nb <- glmmTMB(f, family = nbinom2, data = base, control = ctl)
    cand <- list(Poisson = m_p, NB = m_nb)
  }
  aic  <- tibble(modelo = names(cand), AIC = map_dbl(cand, AIC), BIC = map_dbl(cand, BIC),
                 converge = map_lgl(cand, \(m) isTRUE(m$sdr$pdHess)))
  if (!bin) escolhido <- aic$modelo[which.min(ifelse(aic$converge, aic$AIC, Inf))]
  m <- cand[[escolhido]]
  cat("Modelo final:", escolhido, "\n"); print(aic)

  dg_p <- diag_modelo(m_p) |> mutate(modelo = "Poisson", .before = 1)
  dg_f <- diag_modelo(m)   |> mutate(modelo = paste(escolhido, "(final)"), .before = 1)

  # LRT: as tendências diferem entre áreas / mesorregiões?
  lrt <- bind_rows(
    as_tibble(anova(update(m, . ~ . - ano_c:area), m))[2, ] |> mutate(teste = "ano x área"),
    as_tibble(anova(update(m, . ~ . - ano_c:mesorregiao), m))[2, ] |> mutate(teste = "ano x mesorregião"))

  irr <- tidy(m, effects = "fixed", component = "cond", exponentiate = TRUE, conf.int = TRUE)

  apc_tab <- function(fator) {
    s <- as_tibble(summary(emtrends(m, as.formula(paste("~", fator)), var = "ano_c"), infer = TRUE))
    cl <- grep("lower|lcl", names(s), value = TRUE, ignore.case = TRUE)[1]; cu <- grep("upper|ucl", names(s), value = TRUE, ignore.case = TRUE)[1]
    tibble(fator = fator, nivel = as.character(s[[fator]]), APC = apc(s$ano_c.trend),
           APC_inf = apc(s[[cl]]), APC_sup = apc(s[[cu]]), p = s$p.value)
  }
  apcs <- bind_rows(apc_tab("area"), apc_tab("mesorregiao"))

  # Taxas ajustadas por 1.000 em 2012 e 2022 por mesorregião
  tx <- tryCatch({
    e <- if (bin) emmeans(m, ~ mesorregiao | ano_c, at = list(ano_c = c(0, 10)), type = "response")
         else emmeans(m, ~ mesorregiao | ano_c, at = list(ano_c = c(0, 10)), offset = log(1000), type = "response")
    e <- as_tibble(e) |> mutate(ano = ano_c + ANO_BASE)
    if (bin) e <- e |> mutate(across(c(prob, any_of(c("asymp.LCL", "asymp.UCL", "lower.CL", "upper.CL"))), \(x) 1000 * x))
    e }, error = function(e) tibble())   # por 1.000 estudantes (FEM) ou por 1.000 declarados (PPI)

  # ITS no painel (pandemia 2020) e sensibilidade à proporção de sem declaração
  m_its <- update(m, . ~ . + pos2020 + tempo_pos2020)
  its <- tidy(m_its, effects = "fixed", component = "cond", exponentiate = TRUE, conf.int = TRUE) |>
    filter(term %in% c("ano_c", "pos2020", "tempo_pos2020"))
  m_nd <- tryCatch(update(m, . ~ . + prop_nd), error = function(e) NULL)
  sens <- if (is.null(m_nd)) tibble() else
    tidy(m_nd, effects = "fixed", component = "cond", exponentiate = TRUE, conf.int = TRUE) |>
      filter(term %in% c("ano_c", "prop_nd")) |>
      mutate(irr_ano_sem_ajuste = exp(fixef(m)$cond[["ano_c"]]))

  icc <- tryCatch(as_tibble(as.data.frame(icc(m))), error = function(e) tibble(ICC_adj = NA_real_))
  vc  <- tibble(termo = c("municipio", "municipio:cod_curso"),
                variancia = c(VarCorr(m)$cond$municipio[1, 1], VarCorr(m)$cond[["cod_curso:municipio"]][1, 1]))

  ar1 <- tibble()
  if (RODAR_AR1 && !bin && grepl("_mat$", d_id)) {
    f_ar <- as.formula(paste0(y, " ~ ano_c * area + ano_c * mesorregiao + offset(log(", den,
                              ")) + (1 | municipio) + ar1(ano_f + 0 | cod_curso)"))
    m_ar <- tryCatch(glmmTMB(f_ar, family = nbinom2, data = base), error = function(e) NULL)
    if (!is.null(m_ar)) ar1 <- tibble(AIC_sem_ar1 = AIC(m_nb), AIC_ar1 = AIC(m_ar),
                                      rho = tryCatch(attr(VarCorr(m_ar)$cond$cod_curso, "correlation")[1, 2], error = function(e) NA))
  }

  # Resíduos DHARMa: figura de diagnóstico
  png(file.path(pasta_saida, paste0("fig_04_dharma_", d_id, ".png")), 1400, 600, res = 130)
  plot(simulateResiduals(m, n = 100, seed = 42)); dev.off()

  list(id = d_id, modelo = paste0(escolhido, if (bin) " (OR)" else " (IRR)"), n = nrow(base), formula = f_txt, aic = aic, diag = bind_rows(dg_p, dg_f),
       lrt = lrt, irr = irr, apc = apcs, taxas = tx, its = its, sens = sens, icc = icc, vc = vc, ar1 = ar1)
}

# Execução em paralelo: DESFECHOS=<id> grava glmm_<id>.rds e encerra; MERGE=1 junta os seis e gera tabelas/figuras
if (Sys.getenv("MERGE") == "1") {
  arqs <- file.path(pasta_saida, paste0("glmm_", desfechos$id, ".rds"))
  res <- compact(unlist(lapply(arqs[file.exists(arqs)], readRDS), recursive = FALSE))
} else {
  res <- compact(map(DESFECHOS_RODAR, \(i) tryCatch(ajusta(i), error = function(e) { message("FALHOU ", i, ": ", conditionMessage(e)); NULL })))
  if (length(DESFECHOS_RODAR) == 1 && length(res) == 1) {
    saveRDS(res, file.path(pasta_saida, paste0("glmm_", DESFECHOS_RODAR, ".rds")))
    cat("Salvo", DESFECHOS_RODAR, "\n"); quit(save = "no")
  }
}
stopifnot(length(res) > 0)
juntar <- function(campo) map_dfr(res, \(r) mutate(r[[campo]], desfecho = r$id, .before = 1))
resumo <- map_dfr(res, \(r) tibble(desfecho = r$id, modelo_final = r$modelo, n_obs = r$n, formula = r$formula))
salvar(resumo,        "04_glmm_modelos", con)
salvar(juntar("aic"), "04_glmm_aic", con)
salvar(juntar("diag"),"04_glmm_diagnostico", con)
salvar(juntar("lrt"), "04_glmm_lrt", con)
salvar(juntar("irr"), "04_glmm_irr", con)
salvar(juntar("apc"), "04_glmm_apc", con)
salvar(juntar("taxas"), "04_glmm_taxas_ajustadas", con)
salvar(juntar("its"), "04_glmm_its", con)
salvar(juntar("sens"), "04_glmm_sensibilidade", con)
salvar(juntar("icc"), "04_glmm_icc", con)
salvar(juntar("vc"),  "04_glmm_variancias", con)
# ICC do binomial (feminino): performance::icc falha com variância municipal ~0 (ajuste singular).
# Cálculo manual com variância latente da logística (pi^2/3).
icc_bin <- juntar("vc") |> group_by(desfecho) |>
  summarise(var_municipio = variancia[termo == "municipio"], var_curso = variancia[termo == "municipio:cod_curso"], .groups = "drop") |>
  filter(startsWith(desfecho, "fem")) |>
  mutate(var_latente = pi^2 / 3, icc_municipio = var_municipio / (var_municipio + var_curso + var_latente),
         icc_curso_no_municipio = var_curso / (var_municipio + var_curso + var_latente))
salvar(icc_bin, "04_glmm_icc_binomial", con)
if (any(map_int(res, \(r) nrow(r$ar1)) > 0)) salvar(juntar("ar1"), "04_glmm_ar1", con)

# Figuras: APC por área e mesorregião (modelo final). Uma figura por grupo de desfechos (legível em slide)
apc_all <- juntar("apc") |> left_join(select(desfechos, id, grupo, etapa), by = c("desfecho" = "id")) |>
  mutate(fator = recode(fator, area = "Área do conhecimento", mesorregiao = "Mesorregião"),
         etapa = factor(etapa, c("Ingressantes", "Matriculados", "Concluintes")))
fig_apc <- function(gr, subt, arq) {
  g <- ggplot(filter(apc_all, grupo == gr), aes(APC, reorder(curto(nivel), APC), colour = fator)) +
    geom_vline(xintercept = 0, linetype = 2, colour = "grey50") +
    geom_pointrange(aes(xmin = APC_inf, xmax = APC_sup), size = .35) +
    scale_colour_manual(values = c("Área do conhecimento" = "#14365C", "Mesorregião" = "#B5562B")) +
    facet_grid(fator ~ etapa, scales = "free", space = "free_y") +
    labs(title = paste0("APC anual por área e mesorregião · ", gr, " (GLMM, IC95%)"), subtitle = subt,
         x = "% ao ano", y = NULL, caption = fonte) +
    tema + theme(legend.position = "none", strip.text.y = element_text(angle = 270))
  ggsave(file.path(pasta_saida, arq), g, width = 12, height = 7.2, dpi = 150)
}
fig_apc("PPI", "Variação % anual da taxa de PPI entre declarados (IRR, Binomial Negativa)", "fig_04_apc_glmm_ppi.png")
fig_apc("Feminino", "Variação % anual nas chances de ser mulher (OR, binomial)", "fig_04_apc_glmm_fem.png")
cat("
Concluído. Arquivos em", pasta_saida, "
")
