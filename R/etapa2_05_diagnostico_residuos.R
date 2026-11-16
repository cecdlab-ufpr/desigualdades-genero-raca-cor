# =====================================================================
# Etapa 2 - (8) Diagnóstico dos resíduos dos GLMM finais, em português
# Reajusta só o modelo final de cada desfecho (PPI: binomial negativa; feminino: binomial),
# simula resíduos com o DHARMa e desenha duas figuras legíveis em slide:
#   fig_04_diag_qq.png        resíduo observado x esperado (uma linha de 45° = ajuste perfeito)
#   fig_04_diag_residuos.png  resíduo x valor previsto (faixa horizontal em 0,5 = sem padrão)
# Em paralelo: DESFECHOS=<id> grava diag_<id>.rds e encerra; MERGE=1 junta os seis e desenha.
# Os p-valores dos testes do DHARMa vêm de saidas/etapa2/04_glmm_diagnostico.csv (script 02).
# =====================================================================
source(if (file.exists("R/etapa2_funcoes.R")) "R/etapa2_funcoes.R" else
  "C:/Users/mathe/Downloads/BASE_TRABALHO/R/etapa2_funcoes.R")
suppressPackageStartupMessages({ library(glmmTMB); library(DHARMa) })

ctl <- glmmTMBControl(optCtrl = list(iter.max = 3000, eval.max = 3000))
ids <- if (nzchar(Sys.getenv("DESFECHOS"))) strsplit(Sys.getenv("DESFECHOS"), ",")[[1]] else desfechos$id

if (Sys.getenv("MERGE") != "1") {
  con <- conectar(); on.exit(dbDisconnect(con), add = TRUE)
  painel <- dbGetQuery(con, "SELECT * FROM etapa2.painel_curso") |> as_tibble()
  areas_ok <- painel |> group_by(area, ano) |> summarise(n = n(), .groups = "drop") |> count(area) |> filter(n == 11) |> pull(area)
  ref_area <- painel |> filter(area %in% areas_ok) |> count(area, wt = ing_tot, sort = TRUE) |> slice(1) |> pull(area)
  dados <- painel |> filter(area %in% areas_ok) |>
    mutate(municipio = factor(cod_municipio), cod_curso = factor(cod_curso), area = relevel(factor(area), ref_area),
           mesorregiao = relevel(factor(mesorregiao), "Metropolitana de Curitiba"))
  for (id in ids) {
    d <- desfechos |> filter(id == !!id); y <- d$num; den <- d$den
    base <- dados |> filter(.data[[den]] > 0)
    if (d$grupo == "Feminino") {
      f <- as.formula(paste0("cbind(", y, ", ", den, " - ", y, ") ~ ano_c * area + ano_c * mesorregiao + (1 | municipio/cod_curso)"))
      m <- glmmTMB(f, family = binomial, data = base, control = ctl)
    } else {
      f <- as.formula(paste0(y, " ~ ano_c * area + ano_c * mesorregiao + offset(log(", den, ")) + (1 | municipio/cod_curso)"))
      m <- glmmTMB(f, family = nbinom2, data = base, control = ctl)
    }
    r <- simulateResiduals(m, n = 250, seed = 42)
    out <- tibble(desfecho = id, residuo = r$scaledResiduals, previsto = rank(r$fittedPredictedResponse) / nrow(base))
    saveRDS(out, file.path(pasta_saida, paste0("diag_", id, ".rds")))
    cat("Salvo", id, "\n")
  }
  if (nzchar(Sys.getenv("DESFECHOS"))) quit(save = "no")
}

# ---- junção e figuras ----
arqs <- file.path(pasta_saida, paste0("diag_", desfechos$id, ".rds"))
res <- bind_rows(lapply(arqs[file.exists(arqs)], readRDS)) |>
  left_join(select(desfechos, id, grupo, etapa), by = c("desfecho" = "id")) |>
  mutate(painel = factor(paste(grupo, "·", tolower(etapa)),
                         paste(desfechos$grupo, "·", tolower(desfechos$etapa))))
stopifnot(nrow(res) > 0)

# 1. Observado x esperado: se os resíduos são uniformes, os pontos caem na diagonal
qq <- res |> group_by(painel) |> arrange(residuo, .by_group = TRUE) |>
  mutate(esperado = (row_number() - 0.5) / n()) |> ungroup() |>
  group_by(painel) |> slice(unique(round(seq(1, n(), length.out = 600)))) |> ungroup()
g1 <- ggplot(qq, aes(esperado, residuo)) +
  geom_abline(slope = 1, intercept = 0, colour = "grey55", linetype = 2) +
  geom_line(colour = "#14365C", linewidth = 1) +
  facet_wrap(~painel, ncol = 3) + coord_equal() +
  labs(title = "Os resíduos seguem o que o modelo prevê? Observado × esperado",
       subtitle = "Sobre a diagonal tracejada = bom ajuste. Curva em S = resíduos concentrados no centro",
       x = "Quantil esperado", y = "Resíduo observado", caption = fonte) + tema
ggsave(file.path(pasta_saida, "fig_04_diag_qq.png"), g1, width = 12, height = 7.4, dpi = 150)

# 2. Resíduo x previsto: faixa (25%-75%) deve ficar em torno de 0,25-0,75 e a mediana em 0,5
bin <- res |> mutate(faixa = cut(previsto, breaks = seq(0, 1, 0.05), include.lowest = TRUE)) |>
  group_by(painel, faixa) |>
  summarise(x = mean(previsto), q25 = quantile(residuo, .25), med = median(residuo), q75 = quantile(residuo, .75), .groups = "drop")
g2 <- ggplot(bin, aes(x)) +
  geom_hline(yintercept = c(0.25, 0.75), colour = "grey70", linetype = 3) +
  geom_hline(yintercept = 0.5, colour = "grey55", linetype = 2) +
  geom_ribbon(aes(ymin = q25, ymax = q75), fill = "#9DB9D5", alpha = .7) + scale_x_continuous(breaks = c(0, .5, 1)) +
  geom_line(aes(y = med), colour = "#14365C", linewidth = 1) +
  facet_wrap(~painel, ncol = 3) + scale_y_continuous(limits = c(0, 1)) +
  labs(title = "Há padrão nos erros? Resíduo × valor previsto (ordenado do menor ao maior)",
       subtitle = "Faixa azul = 25% a 75% dos resíduos; linha = mediana. Sem padrão = faixa reta entre 0,25 e 0,75 e mediana em 0,5",
       x = "Valor previsto (posição no ranking)", y = "Resíduo", caption = fonte) + tema
ggsave(file.path(pasta_saida, "fig_04_diag_residuos.png"), g2, width = 12, height = 7.4, dpi = 150)
cat("Concluído. Figuras de diagnóstico em", pasta_saida, "\n")
